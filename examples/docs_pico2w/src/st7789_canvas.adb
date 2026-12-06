--  SPDX-License-Identifier: Apache-2.0
--  Draw on Adafruit's 1.3" 240x240 ST7789 TFT on SPI1: SCK GP10, SI
--  GP11, SO GP12, TCS GP13, D/C GP9, RST GP8. The screen is drawn as
--  six strips of 240x40 pixels with Keel.UI: each strip is painted in
--  RAM, then streamed to the panel by DMA.
with Keel;                 use type Keel.Status;
with Keel.Bus.SPI;         use Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.Clock.RP2350;
with Keel.DMA;
with Keel.DMA.Buffers;
with Keel.DMA.RP2350;
with Keel.Drivers.ST7789;
with Keel.GPIO;            use Keel.GPIO;
with Keel.GPIO.Output_Signature;
with Keel.GPIO.RP2350;     use Keel.GPIO.RP2350;
with Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.UI;              use Keel.UI;
with Keel.UI.Canvas;
with Keel.UI.Canvas.Widgets;

procedure ST7789_Canvas is
   package SPI renames Keel.Bus.SPI.RP2350;

   TFT : SPI.Device (SPI.SPI1, CS => 13);
   DC  : Output_Pin (9);
   RST : Output_Pin (8);

   --  The driver's three needs, each a signature
   package Link is new Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package Pins is new Keel.GPIO.Output_Signature (Output_Pin, Set);
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package ST7789 is new Keel.Drivers.ST7789 (Link, Pins, Timer);

   Strip_Rows : constant := 40;
   package Pixels is new Keel.DMA.Buffers (Color, 240 * Strip_Rows);
   package Strips is new Keel.UI.Canvas (240, Pixels);
   package Widgets is new Strips.Widgets;

   Panel : ST7789.Panel;
   Strip : Strips.Canvas;
   Area  : Keel.DMA.Region;
   Done  : Keel.DMA.Receipt;
   Stat  : Keel.Status;

   --  The whole picture, in screen coordinates; the canvas clips it
   --  to the strip it currently covers
   procedure Paint (C : in out Strips.Canvas) is
   begin
      Strips.Clear (C, Night);
      Widgets.Label (C, (X => 0, Y => 8, Width => 240, Height => 24),
                     "Hello, Keel", Paper, Night, Scale => 3,
                     Align => Widgets.Center);
      Widgets.Gauge (C, (X => 120, Y => 150, Radius => 80, Band => 14,
                         others => <>), Value => 650);
      Strips.Disc (C, 120, 150, 10, Gold);
   end Paint;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.DMA.RP2350.Enable;   --  first, so Open can claim its channel

   SPI.Open (SPI.SPI1, SCK => 10, TX => 11, RX => 12, Stat => Stat);
   SPI.Attach (TFT, ST7789.Panel_Settings, Stat);
   Claim (DC, (Initial => High, others => <>), Stat);
   Claim (RST, (Initial => High, others => <>), Stat);
   ST7789.Reset (RST);
   ST7789.Initialize (Panel, TFT, DC, 0, Stat);
   Keel.Trace.Put_Line ("ST7789: " & Stat'Image);

   for S in 0 .. 240 / Strip_Rows - 1 loop
      Strips.Move_To (Strip, Left => 0, Top => S * Strip_Rows);
      Paint (Strip);
      Pixels.Lend (Strip.Store, Area);
      ST7789.Start_Window
        (Panel, TFT, DC,
         (X => 0, Y => S * Strip_Rows, Across => 240, Down => Strip_Rows),
         Area, Stat);
      exit when Stat /= Keel.Ok;
      ST7789.Finish_Window (Panel, TFT, Done);   --  waits for the DMA
      Pixels.Reclaim (Strip.Store, Done);
   end loop;
   Keel.Trace.Put_Line ("drawn: " & Stat'Image);
   loop
      null;
   end loop;
end ST7789_Canvas;
