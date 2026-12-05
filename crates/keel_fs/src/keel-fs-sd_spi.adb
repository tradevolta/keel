--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with Keel.FS.CRC;

package body Keel.FS.SD_SPI is
   use type Keel.Time.Time;
   subtype SPI_Bytes is Keel.Bus.SPI.Byte_Array;

   --  R1 bits, and the token that starts a data block
   In_Idle : constant Byte := 16#01#;
   Illegal : constant Byte := 16#04#;
   Start_Token : constant Byte := 16#FE#;

   Init_Rate : constant := 400_000;
   Ones : constant SPI_Bytes (0 .. 9) := [others => 16#FF#];

   function After (Ms : Natural) return Keel.Time.Time is
     (Timer.Clock + Keel.Time.Milliseconds (Ms));

   function To_Status (E : Error) return Status is
     (case E is
        when None => Ok,
        when Busy_Bus => In_Use,
        when No_Card | Timeout => Keel.Timeout,
        when others => Not_Supported);

   --  Clock one byte in, sending 0xFF
   procedure Clock_In (B : out Byte) is
      X : SPI_Bytes (0 .. 0) := [16#FF#];
   begin
      Link.Exchange (Bus, X);
      B := X (0);
   end Clock_In;

   procedure Take (C : in out Card; Good : out Boolean) is
      S : Status;
   begin
      Link.Acquire (Bus, S);
      Good := S = Ok;
      if not Good then
         C.Last := Busy_Bus;
      end if;
   end Take;

   --  Chip select high, then eight clocks, so that the card lets go
   --  of its data line before another device uses the bus
   procedure Done is
      S : Status;
   begin
      Link.Release (Bus);
      Write_Deselected (Bus, Ones (0 .. 0), S);
   end Done;

   --  With the bus held: a gap byte, the six-byte command with its
   --  CRC-7, then up to eight bytes for the R1 to come back
   procedure Command (Index : Byte; Arg : Unsigned_32; R1 : out Byte)
   is
      F : SPI_Bytes (0 .. 5);
      B : Byte;
   begin
      Clock_In (B);
      F (0) := 16#40# or Index;
      for I in 1 .. 4 loop
         F (I) := Byte (Shift_Right (Arg, 32 - 8 * I) and 16#FF#);
      end loop;
      F (5) := Shift_Left (CRC.CRC7 (Byte_Array (F (0 .. 4))), 1) or 1;
      Link.Write (Bus, F);
      R1 := 16#FF#;
      for I in 1 .. 8 loop
         Clock_In (R1);
         exit when (R1 and 16#80#) = 0;
      end loop;
   end Command;

   --  A command on its own, and the bytes after its R1 (R3, R7)
   procedure Ask
     (C : in out Card;
      Index : Byte;
      Arg : Unsigned_32;
      R1 : out Byte;
      Extra : out SPI_Bytes;
      Good : out Boolean)
   is
   begin
      R1 := 16#FF#;
      Extra := [others => 16#FF#];
      Take (C, Good);
      if not Good then
         return;
      end if;
      Command (Index, Arg, R1);
      if (R1 and 16#80#) = 0 and then Extra'Length > 0 then
         Link.Exchange (Bus, Extra);
      end if;
      Done;
   end Ask;

   --  With the bus held: wait up to 100 ms for the start token, then
   --  read the block and check its CRC-16
   procedure Read_Data
     (C : in out Card; Data : out SPI_Bytes; Result : out Error)
   is
      Deadline : constant Keel.Time.Time := After (100);
      T : Byte;
      Tail : SPI_Bytes (0 .. 1) := [others => 16#FF#];
   begin
      Data := [others => 16#FF#];
      loop
         Clock_In (T);
         exit when T /= 16#FF# or else Timer.Clock >= Deadline;
      end loop;
      if T = 16#FF# then
         Result := Timeout;
      elsif T /= Start_Token then
         C.Response := T;
         Result := Refused;
      else
         Link.Exchange (Bus, Data);
         Link.Exchange (Bus, Tail);
         Result :=
           (if (Shift_Left (Unsigned_16 (Tail (0)), 8)
                or Unsigned_16 (Tail (1)))
               = CRC.CRC16 (Byte_Array (Data))
            then None else Bad_CRC);
      end if;
   end Read_Data;

   --  A command that answers with a data block (CMD9, CMD17), tried
   --  three times if the block fails its CRC
   procedure Read_Into
     (C : in out Card;
      Index : Byte;
      Arg : Unsigned_32;
      Data : out SPI_Bytes;
      Result : out Error)
   is
      R1 : Byte;
      Good : Boolean;
   begin
      Data := [others => 16#FF#];
      Result := None;
      for Attempt in 1 .. 3 loop
         Take (C, Good);
         if not Good then
            Result := Busy_Bus;
            return;
         end if;
         Command (Index, Arg, R1);
         if R1 = 0 then
            Read_Data (C, Data, Result);
         else
            C.Response := R1;
            Result := (if R1 = 16#FF# then Timeout else Refused);
         end if;
         Done;
         exit when Result /= Bad_CRC or else Attempt = 3;
         C.Retries := C.Retries + 1;
      end loop;
   end Read_Into;

   --  The card's size from its CSD register: version 1.0 (SDSC) or
   --  2.0 (SDHC, SDXC), SD Physical Layer Specification 5.3
   function Size_Of (CSD : SPI_Bytes) return Block_Number is
      function Bits (Hi, Lo : Natural) return Unsigned_32 is
         V : Unsigned_32 := 0;
      begin
         for B in reverse Lo .. Hi loop
            V := V * 2
              + Unsigned_32
                  (Shift_Right
                     (CSD (CSD'First + (127 - B) / 8), B mod 8)
                   and 1);
         end loop;
         return V;
      end Bits;
   begin
      if Bits (127, 126) = 1 then
         return (Bits (69, 48) + 1) * 1024;
      else
         return (Bits (73, 62) + 1)
           * 2**Natural (Bits (49, 47) + 2)
           * 2**Natural (Bits (83, 80)) / 512;
      end if;
   end Size_Of;

   procedure Init (C : in out Card; Stat : out Status) is
      R1 : Byte;
      Good : Boolean;
      S : Status;
      No_Extra : SPI_Bytes (1 .. 0);
      R7, OCR : SPI_Bytes (0 .. 3);
      CSD : SPI_Bytes (0 .. 15);
      Result : Error;
      Version_2 : Boolean;
      Deadline : Keel.Time.Time;

      procedure Fail (E : Error) is
      begin
         C.Kind := None;
         C.Last := E;
         Stat := To_Status (E);
      end Fail;
   begin
      C.Kind := None;
      C.Blocks := 0;
      C.Retries := 0;
      C.Response := 16#FF#;
      Set_Rate (Bus, Init_Rate, S);
      if S /= Ok then
         Fail (Slow_Clock);
         return;
      end if;
      --  At least 74 clocks with chip select high wake the card
      Write_Deselected (Bus, Ones, S);
      if S /= Ok then
         Fail (Busy_Bus);
         return;
      end if;

      --  CMD0 with chip select low: reset, into SPI mode
      R1 := 16#FF#;
      for Attempt in 1 .. 10 loop
         Ask (C, 0, 0, R1, No_Extra, Good);
         exit when not Good or else R1 = In_Idle;
      end loop;
      if R1 /= In_Idle then
         Fail ((if Good then No_Card else Busy_Bus));
         return;
      end if;

      --  CMD8: 2.7-3.6 V and the check pattern 0xAA. A version 1
      --  card calls it illegal.
      Ask (C, 8, 16#1AA#, R1, R7, Good);
      Version_2 := (R1 and Illegal) = 0;
      if not Good
        or else (Version_2
                 and then (R1 /= In_Idle or else R7 (2) /= 1
                           or else R7 (3) /= 16#AA#))
      then
         C.Response := R1;
         Fail ((if Good then Unusable else Busy_Bus));
         return;
      end if;

      --  CMD59: check CRCs on every command and block from now on
      Ask (C, 59, 1, R1, No_Extra, Good);
      if R1 /= In_Idle then
         C.Response := R1;
         Fail ((if Good then Refused else Busy_Bus));
         return;
      end if;

      --  ACMD41 (CMD55 first) until the card leaves the idle state,
      --  for up to a second; HCS set says SDHC is welcome
      Deadline := After (1_000);
      loop
         Ask (C, 55, 0, R1, No_Extra, Good);
         exit when not Good or else (R1 and not In_Idle) /= 0;
         Ask (C, 41, (if Version_2 then 16#4000_0000# else 0), R1,
              No_Extra, Good);
         exit when not Good or else R1 /= In_Idle
           or else Timer.Clock >= Deadline;
      end loop;
      if R1 /= 0 then
         C.Response := R1;
         Fail ((if not Good then Busy_Bus
                elsif R1 = In_Idle then Timeout else Refused));
         return;
      end if;

      --  CMD58 reads the OCR: CCS, bit 30, set on SDHC and SDXC
      if Version_2 then
         Ask (C, 58, 0, R1, OCR, Good);
         if R1 /= 0 then
            C.Response := R1;
            Fail ((if Good then Refused else Busy_Bus));
            return;
         end if;
         C.Kind := (if (OCR (0) and 16#40#) /= 0 then SDHC
                    else SDSC_V2);
      else
         C.Kind := SDSC_V1;
      end if;

      --  CMD16: an SDSC card's block length may not start at 512
      if C.Kind /= SDHC then
         Ask (C, 16, 512, R1, No_Extra, Good);
         if R1 /= 0 then
            C.Response := R1;
            Fail ((if Good then Refused else Busy_Bus));
            return;
         end if;
      end if;

      Read_Into (C, 9, 0, CSD, Result);
      if Result /= None then
         Fail (Result);
         return;
      end if;
      C.Blocks := Size_Of (CSD);
      Set_Rate (Bus, Fast, S);
      C.Last := None;
      Stat := Ok;
   end Init;

   --  SDSC takes a byte address, SDHC a block number
   function Address (C : Card; N : Block_Number) return Unsigned_32 is
     (if C.Kind = SDHC then N else N * Block_Size);

   procedure Read
     (C : in out Card; N : Block_Number; Data : out Block;
      Stat : out Status)
   is
      Buffer : SPI_Bytes (0 .. Block_Size - 1);
   begin
      Data := [others => 16#FF#];
      if C.Kind = None or else N >= C.Blocks then
         C.Last := Refused;
         Stat := Not_Supported;
         return;
      end if;
      Read_Into (C, 17, Address (C, N), Buffer, C.Last);
      Data := Block (Buffer);
      Stat := To_Status (C.Last);
   end Read;

   --  CMD24, a gap byte and the start token, the block and its
   --  CRC-16; then the data response and the busy wait, up to 500 ms
   procedure Write_Once
     (C : in out Card; N : Block_Number; Data : Block)
   is
      Sum : constant Unsigned_16 := CRC.CRC16 (Data);
      Head : constant SPI_Bytes (0 .. 1) := [16#FF#, Start_Token];
      Tail : constant SPI_Bytes (0 .. 1) :=
        [Byte (Shift_Right (Sum, 8)), Byte (Sum and 16#FF#)];
      Deadline : Keel.Time.Time;
      R1, Reply, B : Byte;
      Good : Boolean;
   begin
      Take (C, Good);
      if not Good then
         return;
      end if;
      Command (24, Address (C, N), R1);
      if R1 /= 0 then
         C.Response := R1;
         C.Last := (if R1 = 16#FF# then Timeout else Refused);
         Done;
         return;
      end if;
      Link.Write (Bus, Head);
      Link.Write (Bus, SPI_Bytes (Data));
      Link.Write (Bus, Tail);
      Clock_In (Reply);
      if (Reply and 16#1F#) /= 16#05# then
         C.Response := Reply;
         C.Last := (if (Reply and 16#1F#) = 16#0B# then Bad_CRC
                    else Refused);
      else
         --  The card holds its data line low while it programs
         Deadline := After (500);
         loop
            Clock_In (B);
            exit when B /= 0 or else Timer.Clock >= Deadline;
         end loop;
         C.Last := (if B = 0 then Timeout else None);
      end if;
      Done;
   end Write_Once;

   procedure Write
     (C : in out Card; N : Block_Number; Data : Block;
      Stat : out Status)
   is
   begin
      if C.Kind = None or else N >= C.Blocks then
         C.Last := Refused;
         Stat := Not_Supported;
         return;
      end if;
      for Attempt in 1 .. 3 loop
         Write_Once (C, N, Data);
         exit when C.Last /= Bad_CRC or else Attempt = 3;
         C.Retries := C.Retries + 1;
      end loop;
      Stat := To_Status (C.Last);
   end Write;
end Keel.FS.SD_SPI;
