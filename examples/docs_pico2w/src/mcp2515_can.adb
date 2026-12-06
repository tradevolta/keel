--  SPDX-License-Identifier: Apache-2.0
--  CAN on the Pico 2 W through an MCP2515 module (8 MHz crystal) on
--  SPI0: SCK GP18, SI GP19, SO GP20, CS GP17. At 125 kbit/s it sends
--  a counter as frame 0x123 every second and prints every frame it
--  receives. Loopback mode needs no second node: set Run to Normal on
--  a real bus with a transceiver and a terminated pair.
with Keel;                use type Keel.Status;
with Interfaces;         use type Interfaces.Unsigned_8;
with Keel.Bus.CAN;        use Keel.Bus.CAN;
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers.MCP2515;
with Keel.GPIO.RP2350;
with Keel.Time;           use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure MCP2515_CAN is
   package SPI renames Keel.Bus.SPI.RP2350;
   package Link is new Keel.Bus.SPI.Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package MCP2515 is new Keel.Drivers.MCP2515 (Link, Timer);

   Module : SPI.Device (SPI.SPI0, CS => 17);
   Chip   : MCP2515.Chip;
   Result : Keel.Status;
   Stat   : Keel.Bus.CAN.Status;
   F      : Frame;
   Got    : Boolean;
   Count  : Byte := 0;
   Next   : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   SPI.Open (SPI.SPI0, SCK => 18, TX => 19, RX => 20, Stat => Result);
   SPI.Attach (Module, MCP2515.Chip_Settings, Result);

   MCP2515.Start (Chip, Module, Crystal => 8_000_000, Rate => 125_000,
                  Run => Loopback, Stat => Result);
   Keel.Trace.Put_Line ("MCP2515: " & Result'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      if Keel.Time.Bare.Clock >= Next then
         Count := Count + 1;
         MCP2515.Send (Chip, Module,
                       (Id => Std (16#123#), Length => 2,
                        Data => [Count, 16#AA#, others => 0],
                        others => <>), Stat);
         Keel.Trace.Put_Line ("sent" & Count'Image & ": " & Stat'Image);
         Next := Next + Milliseconds (1_000);
      end if;
      MCP2515.Receive (Chip, Module, F, Got);
      if Got and then F.Id.Kind = Standard_Format then
         Keel.Trace.Put_Line ("got id" & F.Id.Base'Image & ", length"
                              & F.Length'Image & ", first byte"
                              & F.Data (0)'Image);
      end if;
   end loop;
end MCP2515_CAN;
