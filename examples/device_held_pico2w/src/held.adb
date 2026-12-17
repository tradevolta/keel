--  SPDX-License-Identifier: Apache-2.0
--  Experimental: an ST7789 panel, an MCP2515 and a TB6612 channel on
--  a Pico 2 W, all through Keel.Device (the wiring is in Rig and the
--  README). The panel is painted in three bands, red, green and
--  blue, the last by DMA; the MCP2515, in loopback, sends a frame
--  and reads it back; the motor ramps to 50 % and back to 0. All on
--  Keel.Trace.
with Keel;
with Keel.Bus.CAN;
with Keel.Time;              use Keel.Time;
with Keel.Units;             use Keel.Units;
with Keel.Clock.RP2350;      use Keel.Clock.RP2350;
with Keel.DMA;
with Keel.DMA.Buffers;
with Keel.DMA.RP2350;
with Keel.GPIO;              use Keel.GPIO;
with Keel.GPIO.RP2350;       use Keel.GPIO.RP2350;
with Keel.PWM;
with Keel.PWM.RP2350;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Device;            use Keel.Device;
with Keel.Device.ST7789;     use Keel.Device.ST7789;
with Keel.Device.TB6612;
with Interfaces;             use Interfaces;
with Rig;

procedure Held is
   package Screen_SPI renames Rig.Screen_SPI;
   package CAN_SPI renames Rig.CAN_SPI;
   package Motors renames Rig.Motors;
   package CAN renames Keel.Bus.CAN;

   package Pixels is new Keel.DMA.Buffers (Unsigned_16, 240 * 240);

   Result : Keel.Status;
   Stat : Status;
   Frame : Pixels.Buffer;
   Area : Keel.DMA.Region;
   Done : Keel.DMA.Receipt;
   Speed_PWM : Keel.PWM.Setting;
   F : CAN.Frame := (Id => CAN.Std (16#123#), Length => 2,
                     Data => [1 => 16#AB#, 2 => 16#CD#, others => 0],
                     others => <>);
   Got : Boolean;
   Speed : Keel.Device.TB6612.Speed;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Result);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PWM.RP2350.Enable;
   Keel.DMA.RP2350.Enable;

   --  The panel
   Rig.SPI.Open (Rig.SPI.SPI1, SCK => 10, TX => 11, RX => 12,
                 Stat => Result);
   Rig.SPI.Attach (Rig.TFT, (Mode => 0, Max_Rate => 32_000_000), Result);
   Claim (Rig.DC, (Initial => High, others => <>), Result);
   Claim (Rig.RST, (Initial => High, others => <>), Result);
   Rig.TFT_Handle.Open ((Chip_Select_Line => 13, others => <>), Stat);
   Screen_SPI.Open (Rig.Screen, 0, Stat);
   Keel.Trace.Put_Line ("ST7789: " & Stat'Image);
   Screen_SPI.Fill
     (Rig.Screen, (X => 0, Y => 0, Across => 240, Down => 80), Red, Stat);
   Screen_SPI.Fill
     (Rig.Screen, (X => 0, Y => 80, Across => 240, Down => 80), Green,
      Stat);
   Pixels.Fill (Frame, Blue);
   Pixels.Lend (Frame, Area);
   Screen_SPI.Start_Window
     (Rig.Screen, (X => 0, Y => 160, Across => 240, Down => 80), Area,
      Stat);
   if Stat = Ok then
      Screen_SPI.Finish_Window (Rig.Screen, Done, Stat);
      Pixels.Reclaim (Frame, Done);
   end if;
   Keel.Trace.Put_Line ("ST7789 bands: " & Stat'Image);

   --  The CAN controller, in loopback
   Rig.SPI.Open (Rig.SPI.SPI0, SCK => 18, TX => 19, RX => 20,
                 Stat => Result);
   Rig.SPI.Attach (Rig.CAN_Chip, (Mode => 0, Max_Rate => 10_000_000),
                   Result);
   Rig.CAN_Handle.Open ((Chip_Select_Line => 17, others => <>), Stat);
   CAN_SPI.Open (Rig.CAN, 8_000_000, 125_000, Stat, CAN.Loopback);
   Keel.Trace.Put_Line ("MCP2515: " & Stat'Image);
   if Stat = Ok then
      CAN_SPI.Send (Rig.CAN, F, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Milliseconds (5));
      CAN_SPI.Receive (Rig.CAN, F, Got, Stat);
      Keel.Trace.Put_Line
        ("MCP2515 loopback: " & Stat'Image & ", got "
         & Got'Image & ", id" & F.Id.Base'Image);
   end if;

   --  The motor
   Keel.PWM.Solve (Keel.PWM.RP2350.Slice_Limits, Hertz (Sys_Frequency),
                   "20 kHz", Keel.PWM.Trailing_Edge, Speed_PWM, Result);
   Keel.PWM.RP2350.Claim (Rig.Drive, Speed_PWM, Result);
   Claim (Rig.IN1, (Initial => Low, others => <>), Result);
   Claim (Rig.IN2, (Initial => Low, others => <>), Result);
   Claim (Rig.STBY, (Initial => Low, others => <>), Result);
   Rig.Drive_Handle.Open ((others => <>), Stat);
   Motors.Open (Rig.Motor, Stat);
   Motors.Arm (Rig.Motor, Stat);
   Keel.Trace.Put_Line ("TB6612: " & Stat'Image);
   for I in 1 .. 4 loop
      Motors.Set_Speed (Rig.Motor, 100, Stat);
      Keel.Trace.Put_Line
        ("TB6612 speed" & Motors.Speed_Of (Rig.Motor)'Image & " %");
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Milliseconds (500));
   end loop;
   loop
      Speed := Motors.Speed_Of (Rig.Motor);
      exit when Speed = 0;
      Motors.Set_Speed (Rig.Motor, 0, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Milliseconds (500));
   end loop;
   Motors.Disarm (Rig.Motor, Stat);
   Keel.Trace.Put_Line ("TB6612 stopped: " & Stat'Image);
   loop
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Milliseconds (1_000));
   end loop;
end Held;
