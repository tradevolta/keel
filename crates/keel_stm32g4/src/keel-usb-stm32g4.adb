--  SPDX-License-Identifier: Apache-2.0
with System;
with Interfaces;                  use Interfaces;
with Keel.Cortex_M;
with Keel.GPIO.STM32G4;           use Keel.GPIO.STM32G4;
with Keel.USB.Endpoint_Registers; use Keel.USB.Endpoint_Registers;
with STM32G4_SVD;                 use STM32G4_SVD;
with STM32G4_SVD.CRS;             use STM32G4_SVD.CRS;
with STM32G4_SVD.RCC;             use STM32G4_SVD.RCC;

package body Keel.USB.STM32G4 is
   --  The registers, 45.6.1. Raw words, not the SVD's records: an
   --  EPnR's toggle and clear-by-0 bits make a record's
   --  read-modify-write change bits nobody meant to touch.
   type Word_Array is array (Natural range <>) of Unsigned_32
     with Atomic_Components;
   Base : constant := 16#4000_5C00#;
   EPR    : Word_Array (0 .. 7)
     with Import, Address => System'To_Address (Base);
   CNTR   : Unsigned_32
     with Import, Atomic, Address => System'To_Address (Base + 16#40#);
   ISTR   : Unsigned_32
     with Import, Atomic, Address => System'To_Address (Base + 16#44#);
   FNR    : Unsigned_32
     with Import, Atomic, Address => System'To_Address (Base + 16#48#);
   DADDR  : Unsigned_32
     with Import, Atomic, Address => System'To_Address (Base + 16#4C#);
   BTABLE : Unsigned_32
     with Import, Atomic, Address => System'To_Address (Base + 16#50#);
   BCDR   : Unsigned_32
     with Import, Atomic, Address => System'To_Address (Base + 16#58#);

   --  The packet memory: 1 KB, read and written 16 bits at a time
   --  (45.6.2; 32-bit accesses are not allowed)
   type Half_Words is array (0 .. 511) of Unsigned_16
     with Atomic_Components;
   PMA : Half_Words
     with Import, Address => System'To_Address (16#4000_6000#);

   --  ISTR's flags (cleared by writing 0) and CNTR's bits
   CTR    : constant Unsigned_32 := 2**15;
   PMAOVR : constant Unsigned_32 := 2**14;
   ERR    : constant Unsigned_32 := 2**13;
   WKUP   : constant Unsigned_32 := 2**12;
   SUSP   : constant Unsigned_32 := 2**11;
   RESET  : constant Unsigned_32 := 2**10;
   SOF    : constant Unsigned_32 := 2**9;
   ESOF   : constant Unsigned_32 := 2**8;
   L1REQ  : constant Unsigned_32 := 2**7;
   FSUSP  : constant Unsigned_32 := 2**3;
   FRES   : constant Unsigned_32 := 2**0;
   EF     : constant Unsigned_32 := 2**7;
   DPPU   : constant Unsigned_32 := 2**15;

   procedure Clear_Flag (Flag : Unsigned_32) is
   begin
      ISTR := 16#FFFF# and not Flag;
   end Clear_Flag;

   --  The buffer descriptor table at 0 (BTABLE = 0), four half-words
   --  an endpoint: ADDRn_TX, COUNTn_TX, ADDRn_RX, COUNTn_RX. Then
   --  64 bytes to send and 64 to receive for each endpoint, from 40h.
   function TX_Buffer (N : Usable) return Natural is
     (16#40# + 128 * Natural (N));
   function RX_Buffer (N : Usable) return Natural is
     (TX_Buffer (N) + 64);
   function Entry_Of (N : Usable) return Natural is (4 * Natural (N));

   --  COUNTn_RX's top bits: BL_SIZE 1 and NUM_BLOCK 1, two blocks of
   --  32 bytes, room for 64 (Table 431)
   Room_For_64 : constant Unsigned_16 := 2**15 + 1 * 2**10;

   procedure Describe (N : Usable) is
   begin
      PMA (Entry_Of (N))     := Unsigned_16 (TX_Buffer (N));
      PMA (Entry_Of (N) + 1) := 0;
      PMA (Entry_Of (N) + 2) := Unsigned_16 (RX_Buffer (N));
      PMA (Entry_Of (N) + 3) := Room_For_64;
   end Describe;

   function Read (N : Usable) return Register is
     (Register (EPR (Natural (N)) and 16#FFFF#));

   --  Write the word that brings EPnR to C
   procedure Change_To (N : Usable; C : Change) is
   begin
      EPR (Natural (N)) := Unsigned_32 (Write_For (Read (N), C));
   end Change_To;

   type Flags is array (Usable) of Boolean;

   Opened        : Boolean := False;
   Armed         : Flags := [others => False];
   Pending       : Flags := [others => False];
   Error_Count   : Natural := 0;
   Patience      : constant := 1_000_000;

   procedure Open (C : in out Controller; Result : out Status) is
      pragma Unreferenced (C);
      Ready : Boolean := False;
   begin
      Opened := False;
      --  HSI48 on (RCC_CRRCR, 7.4.29), and it clocks USB: CLK48SEL
      --  00 (7.4.26)
      RCC_Periph.RCC_CRRCR.HSI48ON := B_0x1;
      for Try in 1 .. Patience loop
         Ready := RCC_Periph.RCC_CRRCR.HSI48RDY = B_0x1;
         exit when Ready;
      end loop;
      if not Ready then
         Result := Timeout;
         return;
      end if;
      RCC_Periph.RCC_CCIPR.CLK48SEL := B_0x0;

      --  The CRS trims HSI48 against the SOF packets, one each
      --  millisecond: its reset values already sync to USB SOF for
      --  48 MHz (8.4.6), so it only needs enabling
      RCC_Periph.RCC_APB1ENR1.CRSEN := B_0x1;
      RCC_Periph.RCC_APB1ENR1.USBEN := B_0x1;
      CRS_Periph.CR.AUTOTRIMEN := True;
      CRS_Periph.CR.CEN := True;

      --  D- and D+ are the pins' additional functions (DS12288,
      --  Table 12): no alternate function, analog mode keeps the
      --  digital side off them
      Reserve_Analog (A, 11, Result);
      if Result = Ok then
         Reserve_Analog (A, 12, Result);
      end if;
      if Result /= Ok then
         return;
      end if;

      --  The transceiver on (PDWN, bit 1, to 0), then wait its
      --  tSTARTUP (1 us, DS12288) before releasing the reset (45.5.2)
      CNTR := FRES;
      for I in 1 .. 1_000 loop
         Keel.Cortex_M.NOP;
      end loop;
      CNTR := 0;
      ISTR := 0;
      BTABLE := 0;
      BCDR := 0;
      Armed := [others => False];
      Pending := [others => False];
      Error_Count := 0;
      Opened := True;
      Result := Ok;
   end Open;

   function Is_Open (C : Controller) return Boolean is (Opened);

   --  Endpoint 0 after a bus reset: control, both ways NAK, at
   --  address 0, which must happen within 10 ms (45.5.2)
   procedure Restart_Endpoint_0 is
   begin
      for N in Usable loop
         Change_To (N, (RX => Disabled, TX => Disabled,
                        Clear_CTR_RX => True, Clear_CTR_TX => True,
                        Reset_RX => True, Reset_TX => True,
                        Fixed => Register (N)));
      end loop;
      Describe (0);
      Change_To (0, (RX => NAK, TX => NAK,
                     Fixed => Type_Bits (Control), others => <>));
      DADDR := EF;
      Armed := [others => False];
      Pending := [others => False];
   end Restart_Endpoint_0;

   --  Leave both handshakes as they are, clear one CTR flag
   function Clearing (R : Register; RX_Flag : Boolean) return Change is
     ((RX => RX_Of (R), TX => TX_Of (R),
       Clear_CTR_RX => RX_Flag, Clear_CTR_TX => not RX_Flag,
       Fixed => R and Read_Write, others => <>));

   --  As on the RP2350, a reset first, then finished transfers (a
   --  finished IN before an OUT or SETUP on the same endpoint), then
   --  suspend and wake-up. ISTR's EP_ID names the endpoint with the
   --  highest priority whose CTR is set (45.6.1).
   procedure Poll (C : in out Controller; E : out Event) is
      pragma Unreferenced (C);
      S : constant Unsigned_32 := ISTR;
   begin
      if (S and RESET) /= 0 then
         Clear_Flag (RESET);
         Restart_Endpoint_0;
         E := (Kind => Bus_Reset);
         return;
      end if;
      if (S and (ERR or PMAOVR)) /= 0 then
         Error_Count := Error_Count + 1;
         Clear_Flag (S and (ERR or PMAOVR));
      end if;
      if (S and (SOF or ESOF or L1REQ)) /= 0 then
         Clear_Flag (S and (SOF or ESOF or L1REQ));
      end if;

      if (S and CTR) /= 0
        and then S mod 16 <= Unsigned_32 (Last_Endpoint)
      then
         declare
            N : constant Usable := Usable (S mod 16);
            R : constant Register := Read (N);
         begin
            if Is_Set (R, CTR_TX) then
               Change_To (N, Clearing (R, RX_Flag => False));
               Pending (N) := False;
               E := (Kind => Sent, In_Number => N);
            elsif Is_Set (R, Endpoint_Registers.SETUP) then
               E := (Kind => Setup, Packet => [others => 0]);
               for I in 0 .. 3 loop
                  declare
                     H : constant Unsigned_16 :=
                       PMA (RX_Buffer (0) / 2 + I);
                  begin
                     E.Packet (2 * I) := Byte (H and 16#FF#);
                     E.Packet (2 * I + 1) := Byte (Shift_Right (H, 8));
                  end;
               end loop;
               Change_To (N, Clearing (R, RX_Flag => True));
               Armed (0) := False;
               Pending (0) := False;
            else
               Change_To (N, Clearing (R, RX_Flag => True));
               Armed (N) := False;
               E := (Kind => Received, Out_Number => N,
                     Count => Packet_Length'Min
                       (Max_Packet,
                        Natural (PMA (Entry_Of (N) + 3) and 16#3FF#)));
            end if;
         end;
         return;
      end if;

      --  Suspend: FSUSP tells the peripheral, so that bus activity
      --  raises WKUP; software clears it on wake-up (45.5.5)
      if (S and SUSP) /= 0 then
         Clear_Flag (SUSP);
         CNTR := CNTR or FSUSP;
         E := (Kind => Suspend);
         return;
      end if;
      if (S and WKUP) /= 0 then
         Clear_Flag (WKUP);
         CNTR := CNTR and not FSUSP;
         E := (Kind => Resume);
         return;
      end if;
      E := (Kind => None);
   end Poll;

   procedure Open
     (C    : in out Controller;
      E    : Endpoint;
      Kind : Transfer_Type;
      Size : Packet_Length)
   is
      pragma Unreferenced (C, Size);
      N : constant Usable := E.Number;
      R : constant Register := Read (N);
      Fixed : constant Register := Type_Bits (Kind) or Register (N);
   begin
      Describe (N);
      Armed (N) := (if E.Dir = Data_Out then False else Armed (N));
      Pending (N) := (if E.Dir = Data_In then False else Pending (N));
      if E.Dir = Data_In then
         Change_To (N, (RX => RX_Of (R), TX => NAK, Reset_TX => True,
                        Fixed => Fixed, others => <>));
      else
         Change_To (N, (RX => NAK, TX => TX_Of (R), Reset_RX => True,
                        Fixed => Fixed, others => <>));
      end if;
   end Open;

   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array)
   is
      pragma Unreferenced (C);
      First : constant Natural := TX_Buffer (N) / 2;
      R     : constant Register := Read (N);
   begin
      --  Two bytes a half-word, the first in the low byte (45.5.2)
      for I in 0 .. (Data'Length + 1) / 2 - 1 loop
         declare
            Lo : constant Byte := Data (Data'First + 2 * I);
            Hi : constant Byte :=
              (if 2 * I + 1 < Data'Length
               then Data (Data'First + 2 * I + 1) else 0);
         begin
            PMA (First + I) :=
              Unsigned_16 (Lo) or Shift_Left (Unsigned_16 (Hi), 8);
         end;
      end loop;
      PMA (Entry_Of (N) + 1) := Unsigned_16 (Data'Length);
      Pending (N) := True;
      Change_To (N, (RX => RX_Of (R), TX => Valid,
                     Fixed => R and Read_Write, others => <>));
   end Send;

   procedure Arm (C : in out Controller; N : Endpoint_Number) is
      pragma Unreferenced (C);
      R : constant Register := Read (N);
   begin
      Armed (N) := True;
      Change_To (N, (RX => Valid, TX => TX_Of (R),
                     Fixed => R and Read_Write, others => <>));
   end Arm;

   procedure Take
     (C     : in out Controller;
      N     : Endpoint_Number;
      Data  : out Byte_Array;
      Count : out Packet_Length)
   is
      pragma Unreferenced (C);
      First : constant Natural := RX_Buffer (N) / 2;
   begin
      Data := [others => 0];
      Count := Packet_Length'Min
        (Max_Packet, Natural (PMA (Entry_Of (N) + 3) and 16#3FF#));
      for I in 0 .. Count - 1 loop
         Data (Data'First + I) :=
           Byte (Shift_Right (PMA (First + I / 2), 8 * (I mod 2))
                 and 16#FF#);
      end loop;
   end Take;

   --  A halt clears to NAK and DATA0, then the endpoint gets back
   --  what it held: the armed OUT buffer, or the IN packet the host
   --  never took, still in the packet memory
   procedure Stall (C : in out Controller; E : Endpoint; On : Boolean)
   is
      pragma Unreferenced (C);
      N : constant Usable := E.Number;
      R : constant Register := Read (N);
      Fixed : constant Register := R and Read_Write;
   begin
      if E.Dir = Data_In then
         Change_To
           (N, (RX => RX_Of (R),
                TX => (if On then Endpoint_Registers.Stall
                       elsif Pending (N) then Valid else NAK),
                Reset_TX => not On, Fixed => Fixed, others => <>));
      else
         Change_To
           (N, (RX => (if On then Endpoint_Registers.Stall
                       elsif Armed (N) then Valid else NAK),
                TX => TX_Of (R),
                Reset_RX => not On, Fixed => Fixed, others => <>));
      end if;
   end Stall;

   procedure Set_Address (C : in out Controller; A : Device_Address) is
      pragma Unreferenced (C);
   begin
      DADDR := EF or Unsigned_32 (A);
   end Set_Address;

   procedure Connect (C : in out Controller; On : Boolean) is
      pragma Unreferenced (C);
   begin
      BCDR := (if On then DPPU else 0);
   end Connect;

   function Frame (C : Controller) return Natural is
     (Natural (FNR and 16#7FF#));
   function Errors (C : Controller) return Natural is (Error_Count);

   --  FNR's RXDP and RXDM as SIE_STATUS gives them on the RP2350:
   --  0 SE0, 1 J (D+ high), 2 K (D- high)
   function Line_State (C : Controller) return Natural is
     (case Shift_Right (FNR, 14) and 2#11# is
         when 2#10# => 1,
         when 2#01# => 2,
         when 2#11# => 3,
         when others => 0);
end Keel.USB.STM32G4;
