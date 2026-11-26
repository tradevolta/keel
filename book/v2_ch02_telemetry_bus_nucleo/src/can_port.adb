--  SPDX-License-Identifier: Apache-2.0
--  FDCAN1 on the NUCLEO-G474RE: PA12 (FDCAN1_TX, CN10 pin 12) to
--  the transceiver's D input, PA11 (FDCAN1_RX, CN10 pin 14) from
--  its R output (UM2505, Table 16), the transceiver powered from
--  CN6 pin 4 (3V3) and pin 6 (GND). The FDCAN runs from the board's
--  24 MHz crystal, and bus-off needs the CPU to restart it.
with Commands;               use Commands;
with Keel.Bus.CAN.STM32G4;   use Keel.Bus.CAN.STM32G4;

package body Can_Port is
   use type Keel.Status;

   Bus     : Controller (FDCAN1);
   At_Rate : Bit_Rate := 125_000;

   procedure Open
     (Rate : Bit_Rate; Run : Mode; Result : out Keel.Status) is
   begin
      Keel.Bus.CAN.STM32G4.Open (Bus, Rate, Run, Result);
      At_Rate := Rate;
   end Open;

   procedure Close is
   begin
      Keel.Bus.CAN.STM32G4.Close (Bus);
   end Close;

   function Is_Open return Boolean is (Is_Open (Bus));
   function Rate return Bit_Rate is (At_Rate);
   function Running return Mode is (Mode_Of (Bus));
   function Timing return Bit_Timing is (Timing_Of (Bus));
   function Clock return Clock_Hz is (HSE_Hz);

   procedure Set_Clock (Hz : Clock_Hz; Result : out Keel.Status) is
   begin
      Result := (if Hz = HSE_Hz then Keel.Ok else Keel.Not_Supported);
   end Set_Clock;

   procedure Send (C : in out Handle; F : Frame; Stat : out Status) is
      pragma Unreferenced (C);
   begin
      Keel.Bus.CAN.STM32G4.Send (Bus, F, Stat);
   end Send;

   procedure Receive
     (C : in out Handle; F : out Frame; Got : out Boolean)
   is
      pragma Unreferenced (C);
   begin
      Keel.Bus.CAN.STM32G4.Receive (Bus, F, Got);
   end Receive;

   procedure Check (C : in out Handle; H : out Health) is
      pragma Unreferenced (C);
   begin
      Keel.Bus.CAN.STM32G4.Check (Bus, H);
   end Check;

   procedure Restart (C : in out Handle) is
      pragma Unreferenced (C);
   begin
      Keel.Bus.CAN.STM32G4.Restart (Bus);
   end Restart;

   function Waiting return Boolean is (True);

   function Default_Node return Positive is (2);

   function Name return String is
     ("FDCAN1 on PA11/PA12, 24 MHz crystal, classic CAN");

   function Counts return String is
     ("sent " & Image (Sent (Bus)) & ", received " & Image (Received (Bus))
      & ", lost " & Image (Lost (Bus)) & ", restarts "
      & Image (Restarts (Bus)) & ", last error "
      & (case Last_Error (Bus) is
            when None      => "none",
            when Stuff     => "stuff",
            when Form      => "form",
            when Ack       => "ack",
            when Bit1      => "bit1",
            when Bit0      => "bit0",
            when CRC       => "crc",
            when No_Change => "none since the last read"));
end Can_Port;
