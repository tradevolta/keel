--  SPDX-License-Identifier: Apache-2.0
with Ada.Streams; use Ada.Streams;
with Keel.FS;
with Keel.FS.CRC;

package body Fake_SD is
   pragma Warnings (Off, "formal parameter * is not referenced");
   use type Image_Disk.Image_Access;
   use type Keel.Time.Time;

   Kind : Model := Missing;
   Disk : Image_Disk.Image_Access;
   Awake, In_SPI, Ready, App : Boolean := False;
   Pending_Rate, Current_Rate : Natural := 0;
   Polls : Natural := 0;
   Now : Keel.Time.Time := 0;

   --  What the card sends next
   Queue : array (0 .. 2047) of Byte;
   Head, Tail : Natural := 0;

   type Phase is (Command, Wait_Token, Data);
   Mode : Phase := Command;
   Buf : Keel.FS.Byte_Array (0 .. 513);
   Got : Natural := 0;
   Target : Natural := 0;

   procedure Push (B : Byte) is
   begin
      Queue (Tail) := B;
      Tail := (Tail + 1) mod Queue'Length;
   end Push;

   procedure Push_CRC (Data : Keel.FS.Byte_Array) is
      Sum : constant Unsigned_16 := Keel.FS.CRC.CRC16 (Data);
   begin
      Push (Byte (Shift_Right (Sum, 8)));
      Push (Byte (Sum and 16#FF#));
   end Push_CRC;

   procedure Insert (M : Model; Data : Image_Disk.Image_Access) is
   begin
      Kind := M;
      Disk := Data;
      Awake := False;
      In_SPI := False;
      Ready := False;
      App := False;
      CRC_On := False;
      Saw_CMD16 := False;
      Wake_Clocks := 0;
      Fastest_Idle := 0;
      Polls := 0;
      Writes := 0;
      Head := 0;
      Tail := 0;
   end Insert;

   function Blocks return Natural is
     (if Disk = null then 0 else Natural (Disk'Length / 512));

   procedure Put_Bits
     (CSD : in out Keel.FS.Byte_Array; Hi, Lo : Natural;
      V : Unsigned_32)
   is
   begin
      for B in Lo .. Hi loop
         if (Shift_Right (V, B - Lo) and 1) = 1 then
            CSD ((127 - B) / 8) :=
              CSD ((127 - B) / 8) or Shift_Left (1, B mod 8);
         end if;
      end loop;
   end Put_Bits;

   function CSD return Keel.FS.Byte_Array is
      R : Keel.FS.Byte_Array (0 .. 15) := [others => 0];
   begin
      if Kind = SDHC then
         Put_Bits (R, 127, 126, 1);
         Put_Bits (R, 69, 48, Unsigned_32 (Blocks / 1024 - 1));
      else
         Put_Bits (R, 83, 80, 9);
         Put_Bits (R, 73, 62, Unsigned_32 (Blocks / 512 - 1));
         Put_Bits (R, 49, 47, 7);
      end if;
      return R;
   end CSD;

   --  The block an address names, or -1
   function Block_Of (Arg : Unsigned_32) return Integer is
      N : constant Unsigned_32 :=
        (if Kind = SDHC then Arg
         elsif Arg mod 512 /= 0 then Unsigned_32'Last
         else Arg / 512);
   begin
      return (if N < Unsigned_32 (Blocks) then Integer (N) else -1);
   end Block_Of;

   procedure Handle is
      Index : constant Byte := Buf (0) and 16#3F#;
      Arg : constant Unsigned_32 :=
        Shift_Left (Unsigned_32 (Buf (1)), 24)
        or Shift_Left (Unsigned_32 (Buf (2)), 16)
        or Shift_Left (Unsigned_32 (Buf (3)), 8)
        or Unsigned_32 (Buf (4));
      Good_CRC : constant Boolean :=
        Buf (5) = (Shift_Left (Keel.FS.CRC.CRC7 (Buf (0 .. 4)), 1)
                   or 1);
      Idle : Byte;
      N : Integer;
   begin
      if Kind = Missing or else not Awake then
         return;
      end if;
      if not In_SPI and then Index /= 0 then
         return;
      end if;
      Last_Arg := Arg;
      if not Ready then
         Fastest_Idle := Natural'Max (Fastest_Idle, Current_Rate);
      end if;
      Idle := (if Ready then 0 else 1);
      if (CRC_On or else Index in 0 | 8) and then not Good_CRC then
         Push (Idle or 16#08#);
         return;
      end if;
      if Index /= 41 and then Index /= 55 then
         App := False;
      end if;
      case Index is
         when 0 =>
            In_SPI := True;
            Ready := False;
            CRC_On := False;
            Push (1);
         when 8 =>
            if Kind = SDSC_V1 then
               Push (Idle or 16#04#);
            else
               Push (Idle);
               Push (0);
               Push (0);
               Push (Buf (3) and 16#0F#);
               Push (Buf (4));
            end if;
         when 59 =>
            CRC_On := (Arg and 1) = 1;
            Push (Idle);
         when 55 =>
            App := True;
            Push (Idle);
         when 41 =>
            if not App then
               Push (Idle or 16#04#);
               return;
            end if;
            App := False;
            Polls := Polls + 1;
            if Polls >= 3 and then Kind /= Stuck_Idle
              and then (Kind /= SDHC or else (Arg and 16#4000_0000#) /= 0)
            then
               Ready := True;
            end if;
            Push ((if Ready then 0 else 1));
         when 58 =>
            Push (Idle);
            Push ((if Ready then 16#80# else 0)
                  or (if Ready and then Kind = SDHC then 16#40# else 0));
            Push (16#FF#);
            Push (16#80#);
            Push (0);
         when 16 =>
            Saw_CMD16 := True;
            Push ((if Arg = 512 then Idle else Idle or 16#40#));
         when 9 | 17 | 24 =>
            if not Ready then
               Push (Idle or 16#04#);
               return;
            end if;
            if Index = 9 then
               Push (0);
               Push (16#FF#);
               Push (16#FE#);
               for B of CSD loop
                  Push (B);
               end loop;
               Push_CRC (CSD);
               return;
            end if;
            N := Block_Of (Arg);
            if N < 0 then
               Push (16#20#);
            elsif Index = 17 then
               declare
                  B : Keel.FS.Byte_Array (0 .. 511);
               begin
                  for I in B'Range loop
                     B (I) := Byte
                       (Disk (Disk'First
                              + Stream_Element_Offset (N * 512 + I)));
                  end loop;
                  Push (0);
                  Push (16#FF#);
                  Push (16#FF#);
                  Push (16#FE#);
                  for I in B'Range loop
                     Push ((if I = 100 and then Spoil_Reads > 0
                            then B (I) xor 16#10# else B (I)));
                  end loop;
                  Push_CRC (B);
                  if Spoil_Reads > 0 then
                     Spoil_Reads := Spoil_Reads - 1;
                  end if;
               end;
            else
               Push (0);
               Target := N;
               Mode := Wait_Token;
            end if;
         when others =>
            Push (Idle or 16#04#);
      end case;
   end Handle;

   procedure Finish_Write is
      Sum : constant Unsigned_16 :=
        Shift_Left (Unsigned_16 (Buf (512)), 8) or Unsigned_16 (Buf (513));
   begin
      if Spoil_Writes > 0 then
         Buf (200) := Buf (200) xor 1;
         Spoil_Writes := Spoil_Writes - 1;
      end if;
      if CRC_On and then Keel.FS.CRC.CRC16 (Buf (0 .. 511)) /= Sum then
         Push (16#0B#);
         return;
      end if;
      for I in 0 .. 511 loop
         Disk (Disk'First + Stream_Element_Offset (Target * 512 + I)) :=
           Stream_Element (Buf (I));
      end loop;
      Writes := Writes + 1;
      Push (16#05#);
      for I in 1 .. 40 loop
         Push (0);
      end loop;
   end Finish_Write;

   --  One byte each way, chip select low
   function Clock_Byte (B : Byte) return Byte is
      R : Byte := 16#FF#;
   begin
      if Head /= Tail then
         R := Queue (Head);
         Head := (Head + 1) mod Queue'Length;
      end if;
      case Mode is
         when Command =>
            if Got > 0 or else (B and 16#C0#) = 16#40# then
               Buf (Got) := B;
               Got := Got + 1;
               if Got = 6 then
                  Got := 0;
                  Handle;
               end if;
            end if;
         when Wait_Token =>
            if B = 16#FE# then
               Mode := Data;
               Got := 0;
            end if;
         when Data =>
            Buf (Got) := B;
            Got := Got + 1;
            if Got = 514 then
               Got := 0;
               Mode := Command;
               Finish_Write;
            end if;
      end case;
      return R;
   end Clock_Byte;

   procedure Acquire (D : in out Device; Stat : out Status) is
   begin
      Current_Rate := Pending_Rate;
      Stat := Ok;
   end Acquire;

   procedure Release (D : in out Device) is
   begin
      Head := Tail;
      Mode := Command;
      Got := 0;
   end Release;

   procedure Write (D : in out Device; Data : Byte_Array) is
      Ignored : Byte;
   begin
      for B of Data loop
         Ignored := Clock_Byte (B);
      end loop;
   end Write;

   procedure Exchange (D : in out Device; Data : in out Byte_Array) is
   begin
      for B of Data loop
         B := Clock_Byte (B);
      end loop;
   end Exchange;

   procedure Start_Stream
     (D : in out Device;
      From : Keel.DMA.Region;
      Count : Positive;
      Stat : out Status)
   is
   begin
      Stat := Not_Supported;
   end Start_Stream;

   procedure Finish_Stream
     (D : in out Device; Done : out Keel.DMA.Receipt)
   is
      Nothing : Keel.DMA.Receipt;
   begin
      Done := Nothing;
   end Finish_Stream;

   procedure Set_Rate
     (D : in out Device; Max : Bit_Rate; Stat : out Status) is
   begin
      Pending_Rate := Max;
      Stat := Ok;
   end Set_Rate;

   --  Clocks with chip select high: they wake a card that has just
   --  had power, and do nothing else
   procedure Write_Deselected
     (D : in out Device; Data : Byte_Array; Stat : out Status) is
   begin
      Current_Rate := Pending_Rate;
      Wake_Clocks := Wake_Clocks + 8 * Data'Length;
      if Wake_Clocks >= 74 then
         Awake := True;
      end if;
      Stat := Ok;
   end Write_Deselected;

   function Rate return Natural is (Current_Rate);

   function Clock return Keel.Time.Time is
   begin
      Now := Now + Keel.Time.Microseconds (10);
      return Now;
   end Clock;

   procedure Wait_Until (Deadline : Keel.Time.Time) is
   begin
      if Deadline > Now then
         Now := Deadline;
      end if;
   end Wait_Until;
end Fake_SD;
