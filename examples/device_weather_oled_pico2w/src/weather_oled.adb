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
with Keel.Device.BME280; use Keel.Device.BME280;
with Keel.Device.BME280.I2C;
with Keel.Device.OLED;
with Keel.Device.OLED.SSD1306;
with Rig;

procedure Weather_Oled is
   package BME280 renames Keel.Device.BME280.I2C;
   package SSD1306 renames Keel.Device.OLED.SSD1306;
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
   R : Reading;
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

   Rig.Sensor_Device.Open
     ((Device_Address => Default_I2C_Address), Stat);
   Rig.Screen_Device.Open
     ((Device_Address => Keel.Device.OLED.Default_I2C_Address),
      Stat);
   BME280.Open (Rig.Sensor, Stat);
   if Stat /= Ok then
      Stop ("BME280", Stat);
   end if;
   SSD1306.Open (Rig.Screen, Stat);
   if Stat /= Ok then
      Stop ("SSD1306", Stat);
   end if;

   Next := Keel.Time.Bare.Clock;
   loop
      BME280.Set_Power_Mode (Rig.Sensor, Forced, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock
         + BME280.Measurement_Duration (Rig.Sensor));
      BME280.Read (Rig.Sensor, R, Stat);

      SSD1306.Clear (Rig.Screen);
      SSD1306.Draw_String (Rig.Screen, 0, 0, "Keel weather");
      SSD1306.Draw_Horizontal_Line (Rig.Screen, 0, 10, 128);
      if Stat = Ok then
         SSD1306.Draw_String
           (Rig.Screen, 0, 20, "T " & Fixed (R.Temperature) & " C");
         SSD1306.Draw_String
           (Rig.Screen, 0, 36, "P " & Fixed (R.Pressure) & " hPa");
         SSD1306.Draw_String
           (Rig.Screen, 0, 52, "H " & Fixed (R.Humidity) & " %");
         Keel.Trace.Put_Line
           ("T " & Fixed (R.Temperature) & " C, P "
            & Fixed (R.Pressure) & " hPa, H " & Fixed (R.Humidity)
            & " %");
      else
         SSD1306.Draw_String
           (Rig.Screen, 0, 28, "BME280 " & Stat'Image);
         Keel.Trace.Put_Line ("weather_oled: read: " & Stat'Image);
      end if;
      SSD1306.Flush (Rig.Screen, Stat);

      Next := Next + Milliseconds (2_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end Weather_Oled;
