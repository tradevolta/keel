--  SPDX-License-Identifier: Apache-2.0
with System;
with Interfaces;         use Interfaces;
with RP2350_SVD;         use RP2350_SVD;
with RP2350_SVD.Atomic;
with RP2350_SVD.RESETS;  use RP2350_SVD.RESETS;
with RP2350_SVD.USB;     use RP2350_SVD.USB;
with Keel.Clock.RP2350;
with Keel.Cortex_M;

package body Keel.USB.RP2350 is
   package Reset_Bits is new RP2350_SVD.Atomic (RESET_Register);
   use type Keel.Clock.Frequency;

   --  The DPSRAM (12.7.3.7): 256 bytes of control words, then the
   --  buffers. It takes 8, 16 and 32 bit accesses, so the buffers
   --  are bytes and the control words are words.
   DPRAM_Base : constant := 16#5010_0000#;
   type Byte_Memory is array (0 .. 4095) of Byte
     with Volatile_Components;
   type Word_Memory is array (0 .. 63) of Unsigned_32
     with Atomic_Components;
   Buffers : Byte_Memory
     with Import, Address => System'To_Address (DPRAM_Base);
   Words   : Word_Memory
     with Import, Address => System'To_Address (DPRAM_Base);

   --  BUFF_STATUS as a word: bit 2n is EPn IN, 2n + 1 EPn OUT, each
   --  written 1 to clear
   Buff_Status : Unsigned_32
     with Import, Volatile_Full_Access,
          Address => System'To_Address (16#5011_0058#);

   --  Table 1304, the endpoint control word, and Table 1305, the
   --  buffer control word (buffer 0, the low half)
   Enable_Endpoint   : constant Unsigned_32 := 2**31;
   Interrupt_Per_Buf : constant Unsigned_32 := 2**29;
   Full              : constant Unsigned_32 := 2**15;
   Last_Buffer       : constant Unsigned_32 := 2**14;
   PID_1             : constant Unsigned_32 := 2**13;
   Send_Stall        : constant Unsigned_32 := 2**11;
   Available         : constant Unsigned_32 := 2**10;

   function Control_Word (E : Endpoint) return Natural is
     (2 * Natural (E.Number) + (if E.Dir = Data_Out then 1 else 0))
     with Pre => E.Number >= 1;
   function Buffer_Word (E : Endpoint) return Natural is
     (32 + 2 * Natural (E.Number)
      + (if E.Dir = Data_Out then 1 else 0));

   --  EP0's one buffer, at 100h, serves both directions; then 64
   --  bytes for each other endpoint and direction, from 180h
   function Buffer_Of (E : Endpoint) return Natural is
     (if E.Number = 0 then 16#100#
      else 16#180# + 64 * (2 * (Natural (E.Number) - 1)
                           + (if E.Dir = Data_Out then 1 else 0)));

   --  The length the controller wrote back for a packet received
   function Received_Length (N : Endpoint_Number) return Packet_Length
   is (Packet_Length'Min
         (Max_Packet,
          Natural (Words (Buffer_Word ((N, Data_Out))) and 16#3FF#)));

   type Flags is array (Endpoint_Number, Direction) of Boolean;
   type Lengths is array (Endpoint_Number) of Packet_Length;

   Opened       : Boolean := False;
   Next_PID_1   : Flags := [others => [others => False]];
   Armed        : Flags := [others => [others => False]];
   Pending      : Flags := [others => [others => False]];
   Pending_Size : Lengths := [others => 0];
   Was_Suspended : Boolean := False;
   Error_Count  : Natural := 0;

   --  Hand a buffer to the controller: the length, PID and FULL
   --  first, then AVAILABLE once clk_usb has seen them (12.7.3.7.1).
   --  RP2350's double-read fix makes the order a habit more than a
   --  need, but it costs four cycles.
   procedure Hand_Over (E : Endpoint; Length : Packet_Length) is
      Word : Unsigned_32 := Unsigned_32 (Length);
   begin
      if Next_PID_1 (E.Number, E.Dir) then
         Word := Word or PID_1;
      end if;
      if E.Dir = Data_In then
         Word := Word or Full or Last_Buffer;
      end if;
      Next_PID_1 (E.Number, E.Dir) := not Next_PID_1 (E.Number, E.Dir);
      Words (Buffer_Word (E)) := Word;
      for I in 1 .. 4 loop
         Keel.Cortex_M.NOP;
      end loop;
      Words (Buffer_Word (E)) := Word or Available;
   end Hand_Over;

   procedure Open (C : in out Controller; Result : out Status) is
      pragma Unreferenced (C);
   begin
      --  clk_usb at 48 MHz, and clk_sys 10% faster (RP2350-E12)
      if not Keel.Clock.RP2350.USB_Clock_Running
        or else Keel.Clock.RP2350.Sys_Frequency < 52_800_000
      then
         Opened := False;
         Result := Not_Supported;
         return;
      end if;
      Reset_Bits.Set
        (RESETS_Periph.RESET,
         (Reset_Bits.No_Bits with delta USBCTRL => True));
      Reset_Bits.Clear
        (RESETS_Periph.RESET,
         (Reset_Bits.No_Bits with delta USBCTRL => True));
      loop
         exit when RESETS_Periph.RESET_DONE.USBCTRL;
      end loop;
      for B of Buffers loop
         B := 0;
      end loop;

      --  The PHY, controlled by this controller, with D+'s pull-up
      --  under software control; VBUS taken as present, since the
      --  Pico 2 W runs from it (12.7.2.2.1)
      USB_Periph.USB_MUXING := (TO_PHY => True, SOFTCON => True,
                                others => <>);
      USB_Periph.USB_PWR := (VBUS_DETECT => True,
                             VBUS_DETECT_OVERRIDE_EN => True,
                             others => <>);
      --  A device, out of isolation: PHY_ISO resets to 1 on RP2350
      USB_Periph.MAIN_CTRL := (CONTROLLER_EN => True,
                               HOST_NDEVICE  => False,
                               PHY_ISO       => False,
                               others        => <>);
      --  BUFF_STATUS for every EP0 buffer; a device's D+ and D- need
      --  no pull-downs, and the pull-up waits for Connect
      USB_Periph.SIE_CTRL := (EP0_INT_1BUF => True,
                              PULLDOWN_EN  => False,
                              others       => <>);
      Next_PID_1 := [others => [others => False]];
      Armed := [others => [others => False]];
      Pending := [others => [others => False]];
      Was_Suspended := False;
      Error_Count := 0;
      Opened := True;
      Result := Ok;
   end Open;

   function Is_Open (C : Controller) return Boolean is (Opened);

   --  One event, the most urgent first: a bus reset, then finished
   --  buffers, lowest endpoint first, then a setup packet. A
   --  finished buffer goes before a setup because the host can only
   --  send the setup once the last transfer's status stage is done,
   --  and the stack acts on that (SET_ADDRESS does) when it sees it.
   procedure Poll (C : in out Controller; E : out Event) is
      pragma Unreferenced (C);
      S    : constant SIE_STATUS_Register := USB_Periph.SIE_STATUS;
      Done : constant Unsigned_32 := Buff_Status;
   begin
      if S.CRC_ERROR or else S.BIT_STUFF_ERROR or else S.RX_TIMEOUT
        or else S.DATA_SEQ_ERROR or else S.RX_OVERFLOW
      then
         Error_Count := Error_Count + 1;
         USB_Periph.SIE_STATUS :=
           (CRC_ERROR => True, BIT_STUFF_ERROR => True,
            RX_TIMEOUT => True, DATA_SEQ_ERROR => True,
            RX_OVERFLOW => True, others => <>);
      end if;

      if S.BUS_RESET then
         USB_Periph.SIE_STATUS := (BUS_RESET => True, others => <>);
         USB_Periph.ADDR_ENDP := (others => <>);
         Next_PID_1 := [others => [others => False]];
         Armed := [others => [others => False]];
         Pending := [others => [others => False]];
         Buff_Status := Done;
         Was_Suspended := False;
         E := (Kind => Bus_Reset);
         return;
      end if;

      if Done /= 0 then
         for Bit in 0 .. 31 loop
            if (Done and 2**Bit) /= 0 then
               Buff_Status := 2**Bit;
               declare
                  N : constant Endpoint_Number :=
                    Endpoint_Number (Bit / 2);
               begin
                  if Bit mod 2 = 0 then
                     Pending (N, Data_In) := False;
                     E := (Kind => Sent, In_Number => N);
                  else
                     Armed (N, Data_Out) := False;
                     E := (Kind => Received, Out_Number => N,
                           Count => Received_Length (N));
                  end if;
               end;
               return;
            end if;
         end loop;
      end if;

      if S.SETUP_REC then
         USB_Periph.SIE_STATUS := (SETUP_REC => True, others => <>);
         --  A setup is DATA0; what follows it, either way, is DATA1
         Next_PID_1 (0, Data_In) := True;
         Next_PID_1 (0, Data_Out) := True;
         Pending (0, Data_In) := False;
         Armed (0, Data_Out) := False;
         E := (Kind => Setup, Packet => [others => 0]);
         for I in 0 .. 7 loop
            E.Packet (I) := Buffers (I);
         end loop;
         return;
      end if;

      --  SUSPENDED is a level: report it as it changes
      if S.SUSPENDED /= Was_Suspended then
         Was_Suspended := S.SUSPENDED;
         E := (if S.SUSPENDED then (Kind => Suspend)
               else (Kind => Resume));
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
      Type_Bits : constant Unsigned_32 :=
        Unsigned_32 (Transfer_Type'Pos (Kind)) * 2**26;
   begin
      Next_PID_1 (E.Number, E.Dir) := False;
      Armed (E.Number, E.Dir) := False;
      Pending (E.Number, E.Dir) := False;
      Words (Buffer_Word (E)) := 0;
      --  EP0 has no endpoint control word: SIE_CTRL is its own
      if E.Number /= 0 then
         Words (Control_Word (E)) :=
           Enable_Endpoint or Interrupt_Per_Buf or Type_Bits
           or Unsigned_32 (Buffer_Of (E));
      end if;
   end Open;

   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array)
   is
      pragma Unreferenced (C);
      Base : constant Natural := Buffer_Of ((N, Data_In));
   begin
      for I in 0 .. Data'Length - 1 loop
         Buffers (Base + I) := Data (Data'First + I);
      end loop;
      Pending (N, Data_In) := True;
      Pending_Size (N) := Data'Length;
      Hand_Over ((N, Data_In), Data'Length);
   end Send;

   procedure Arm (C : in out Controller; N : Endpoint_Number) is
      pragma Unreferenced (C);
   begin
      Armed (N, Data_Out) := True;
      Hand_Over ((N, Data_Out), Max_Packet);
   end Arm;

   procedure Take
     (C     : in out Controller;
      N     : Endpoint_Number;
      Data  : out Byte_Array;
      Count : out Packet_Length)
   is
      pragma Unreferenced (C);
      Base : constant Natural := Buffer_Of ((N, Data_Out));
   begin
      Data := [others => 0];
      Count := Received_Length (N);
      for I in 0 .. Count - 1 loop
         Data (Data'First + I) := Buffers (Base + I);
      end loop;
   end Take;

   --  On EP0 the buffer's STALL bit only counts with EP_STALL_ARM,
   --  which the next setup packet clears (12.7.3.8.1). Clearing a
   --  halt restarts the endpoint at DATA0 (USB 2.0, 9.4.5) and
   --  hands back what it held: an armed OUT buffer, or an IN packet
   --  the host never took, still in the DPSRAM.
   procedure Stall (C : in out Controller; E : Endpoint; On : Boolean)
   is
      pragma Unreferenced (C);
   begin
      if On then
         if E.Number = 0 then
            USB_Periph.EP_STALL_ARM :=
              (EP0_IN  => E.Dir = Data_In or else
                          USB_Periph.EP_STALL_ARM.EP0_IN,
               EP0_OUT => E.Dir = Data_Out or else
                          USB_Periph.EP_STALL_ARM.EP0_OUT,
               others  => <>);
         end if;
         Words (Buffer_Word (E)) := Send_Stall;
      else
         Words (Buffer_Word (E)) := 0;
         Next_PID_1 (E.Number, E.Dir) := False;
         if E.Dir = Data_Out and then Armed (E.Number, Data_Out) then
            Hand_Over (E, Max_Packet);
         elsif E.Dir = Data_In and then Pending (E.Number, Data_In)
         then
            Hand_Over (E, Pending_Size (E.Number));
         end if;
      end if;
   end Stall;

   procedure Set_Address (C : in out Controller; A : Device_Address) is
      pragma Unreferenced (C);
   begin
      USB_Periph.ADDR_ENDP :=
        (ADDRESS => ADDR_ENDP_ADDRESS_Field (A), others => <>);
   end Set_Address;

   procedure Connect (C : in out Controller; On : Boolean) is
      pragma Unreferenced (C);
   begin
      USB_Periph.SIE_CTRL.PULLUP_EN := On;
   end Connect;

   function Frame (C : Controller) return Natural is
     (Natural (USB_Periph.SOF_RD.COUNT));
   function Errors (C : Controller) return Natural is (Error_Count);
   function Line_State (C : Controller) return Natural is
     (Natural (USB_Periph.SIE_STATUS.LINE_STATE));
end Keel.USB.RP2350;
