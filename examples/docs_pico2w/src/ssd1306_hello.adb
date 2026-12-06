--  SPDX-License-Identifier: Apache-2.0
--  Draw a frame and a diagonal on a 128x64 SSD1306 OLED on I2C0
--  (SDA GP4, SCL GP5). The driver keeps a frame in RAM; Set changes
--  pixels in it and Flush sends it to the panel.
with Keel;                 use type Keel.Status;
with Keel.Bus.I2C;         use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;  use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers;         use Keel.Drivers;
with Keel.Drivers.SSD1306;
with Keel.GPIO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

procedure SSD1306_Hello is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package OLED is new Keel.Drivers.SSD1306 (Port);
   use OLED;

   Bus     : Controller (I2C0);
   Panel   : Device;
   Picture : Frame;
   Result  : Keel.Status;
   Stat    : Reading_Status;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Result);

   Initialize (Panel, Bus, Stat, Addr => Address_SA0_Low);   --  0x3C
   Keel.Trace.Put_Line ("SSD1306: " & Stat'Image);

   Clear (Picture);
   for X in Column loop
      Set (Picture, X, 0);
      Set (Picture, X, Row'Last);
   end loop;
   for Y in Row loop
      Set (Picture, 0, Y);
      Set (Picture, Column'Last, Y);
      Set (Picture, Y * 2, Y);   --  a diagonal
   end loop;
   Flush (Panel, Bus, Picture, Stat);
   Keel.Trace.Put_Line ("flush: " & Stat'Image);
   loop
      null;
   end loop;
end SSD1306_Hello;
