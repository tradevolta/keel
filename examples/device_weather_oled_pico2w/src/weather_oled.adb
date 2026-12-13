--  SPDX-License-Identifier: Apache-2.0
--  Experimental: a BME280 (0x77) and a 128 x 64 SSD1306 (0x3C)
--  on one I2C bus, through Keel.Device. Every two seconds: a forced
--  measurement, three lines on the screen, and the same line on
--  Keel.Trace.
with Keel;
with Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time; use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Device; use Keel.Device;
with Keel.Device.Bmxx80; use Keel.Device.Bmxx80;
with Keel.Device.Bmxx80.Bme280;
with Keel.Device.Ssd13xx;
with Keel.Device.Ssd13xx.Ssd1306;
with Rig;

procedure Weather_Oled is
   package Bme280 renames Keel.Device.Bmxx80.Bme280;
   package Ssd1306 renames Keel.Device.Ssd13xx.Ssd1306;
   use type Keel.Status;

   --  V hundredths as "-12.34"
   function Fixed (V : Integer) return String is
      A : constant Natural := abs V;
      W : constant String := Natural'Image (A / 100);
      F : constant String := Natural'Image (100 + A mod 100);
   begin
      return (if V < 0 then "-" else "")
        & W (W'First + 1 .. W'Last) & "."
        & F (F'First + 2 .. F'Last);
   end Fixed;

   procedure Stop (What : String; Stat : Status) is
   begin
      Keel.Trace.Put_Line ("weather_oled: " & What & ": " & Stat'Image);
      loop
         null;
      end loop;
   end Stop;

   Result : Keel.Status;
   Stat : Status;
   R : Read_Result;
   Next : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.Bus.I2C.RP2350.Open
     (Rig.Bus, SDA => Rig.SDA, SCL => Rig.SCL, Rate => 400_000,
      Result => Result);
   if Result /= Keel.Ok then
      Keel.Trace.Put_Line ("weather_oled: bus: " & Result'Image);
      loop
         null;
      end loop;
   end if;

   Rig.Sensor_Device.Create
     ((Device_Address => Default_I2c_Address), Stat);
   Rig.Screen_Device.Create
     ((Device_Address => Keel.Device.Ssd13xx.Default_I2c_Address),
      Stat);
   Bme280.Open (Rig.Sensor, Stat);
   if Stat /= Ok then
      Stop ("BME280", Stat);
   end if;
   Ssd1306.Open (Rig.Screen, Stat);
   if Stat /= Ok then
      Stop ("SSD1306", Stat);
   end if;

   Next := Keel.Time.Bare.Clock;
   loop
      Bme280.Set_Power_Mode (Rig.Sensor, Forced, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock
         + Bme280.Get_Measurement_Duration (Rig.Sensor));
      Bme280.Read (Rig.Sensor, R, Stat);

      Ssd1306.Clear_Screen (Rig.Screen);
      Ssd1306.Draw_String (Rig.Screen, 0, 0, "Keel weather");
      Ssd1306.Draw_Horizontal_Line (Rig.Screen, 0, 10, 128);
      if Stat = Ok then
         Ssd1306.Draw_String
           (Rig.Screen, 0, 20, "T " & Fixed (R.Temperature) & " C");
         Ssd1306.Draw_String
           (Rig.Screen, 0, 36, "P " & Fixed (R.Pressure) & " hPa");
         Ssd1306.Draw_String
           (Rig.Screen, 0, 52, "H " & Fixed (R.Humidity) & " %");
         Keel.Trace.Put_Line
           ("T " & Fixed (R.Temperature) & " C, P "
            & Fixed (R.Pressure) & " hPa, H " & Fixed (R.Humidity)
            & " %");
      else
         Ssd1306.Draw_String
           (Rig.Screen, 0, 28, "BME280 " & Stat'Image);
         Keel.Trace.Put_Line ("weather_oled: read: " & Stat'Image);
      end if;
      Ssd1306.Display (Rig.Screen, Stat);

      Next := Next + Milliseconds (2_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end Weather_Oled;
