--  SPDX-License-Identifier: Apache-2.0
--  An MCP2515 module on SPI0: SCK on GP18 (pin 24), SI from GP19
--  (pin 25, SPI0 TX), SO to GP20 (pin 26, SPI0 RX), CS on GP17 (pin
--  22) and INT to GP21 (pin 27). The kit's module runs at 5 V from
--  VBUS (pin 40), so SCK, SI and CS go through a 74AHCT125; SO and
--  INT come straight back, the RP2350's pins taking 5 V while IOVDD
--  is up. The module's crystal is 8 MHz; "can start" takes another.
with Commands;               use Commands;
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.Drivers.MCP2515;
with Keel.GPIO;              use Keel.GPIO;
with Keel.GPIO.RP2350;       use Keel.GPIO.RP2350;
with Keel.Time;
with Keel.Time.Bare;

package body Can_Port is
   package SPI renames Keel.Bus.SPI.RP2350;
   use type Keel.Status;

   Link_Device : SPI.Device (SPI.SPI0, CS => 17);
   Int_Pin     : Input_Pin (21);

   package Link is new Keel.Bus.SPI.Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package MCP2515 is new Keel.Drivers.MCP2515 (Link, Timer);

   Chip     : MCP2515.Chip;
   Crystal  : Clock_Hz := 8_000_000;
   At_Rate  : Bit_Rate := 125_000;
   Wired    : Boolean  := False;   --  SPI0, CS and INT set up
   Is_Up    : Boolean  := False;

   procedure Wire (Result : out Keel.Status) is
   begin
      SPI.Open (SPI.SPI0, SCK => 18, TX => 19, RX => 20, Stat => Result);
      if Result = Keel.Ok then
         SPI.Attach (Link_Device, MCP2515.Chip_Settings, Result);
      end if;
      if Result = Keel.Ok then
         Claim (Int_Pin, (Bias => Pull_Up), Result);
      end if;
      Wired := Result = Keel.Ok;
   end Wire;

   procedure Open
     (Rate : Bit_Rate; Run : Mode; Result : out Keel.Status) is
   begin
      if not Wired then
         Wire (Result);
         if Result /= Keel.Ok then
            return;
         end if;
      end if;
      MCP2515.Start (Chip, Link_Device, Crystal, Rate, Run, Result);
      At_Rate := Rate;
      Is_Up := Result = Keel.Ok;
   end Open;

   procedure Close is
   begin
      Is_Up := False;
   end Close;

   function Is_Open return Boolean is (Is_Up);
   function Rate return Bit_Rate is (At_Rate);
   function Running return Mode is (MCP2515.Mode_Of (Chip));
   function Timing return Bit_Timing is (MCP2515.Timing_Of (Chip));
   function Clock return Clock_Hz is (Crystal);

   procedure Set_Clock (Hz : Clock_Hz; Result : out Keel.Status) is
   begin
      Crystal := Hz;
      Result := Keel.Ok;
   end Set_Clock;

   procedure Send (C : in out Handle; F : Frame; Stat : out Status) is
      pragma Unreferenced (C);
   begin
      MCP2515.Send (Chip, Link_Device, F, Stat);
   end Send;

   procedure Receive
     (C : in out Handle; F : out Frame; Got : out Boolean)
   is
      pragma Unreferenced (C);
   begin
      MCP2515.Receive (Chip, Link_Device, F, Got);
   end Receive;

   procedure Check (C : in out Handle; H : out Health) is
      pragma Unreferenced (C);
   begin
      MCP2515.Check (Chip, Link_Device, H);
   end Check;

   --  The MCP2515 leaves bus-off by itself, after 128 runs of 11
   --  recessive bits (datasheet 6.7)
   procedure Restart (C : in out Handle) is
      pragma Unreferenced (C);
   begin
      null;
   end Restart;

   function Waiting return Boolean is
     (not Wired or else Get (Int_Pin) = Low);

   function Default_Node return Positive is (1);

   function Name return String is
     ("MCP2515 on SPI0 (GP18-20, CS GP17, INT GP21), "
      & Image (Crystal / 1_000_000) & " MHz crystal");

   function Counts return String is
     ("sent " & Image (MCP2515.Sent (Chip))
      & ", received " & Image (MCP2515.Received (Chip))
      & ", lost " & Image (MCP2515.Overruns (Chip)));
end Can_Port;
