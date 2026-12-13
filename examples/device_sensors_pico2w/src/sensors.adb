--  SPDX-License-Identifier: Apache-2.0
--  Experimental: an MPU-6050, a DS18B20 and 8 WS2812 LEDs on a
--  Pico 2 W, all through Keel.Device (the wiring is in Rig and the
--  README). Twice a second: the acceleration, rotation and both
--  temperatures on Keel.Trace, and the LEDs a bar of tilt along X,
--  red one way and blue the other. The DS18B20 converts for a
--  second (750 ms at 12 bits) between reads.
with Keel;
with Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;      use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.OneWire;
with Keel.PIO.RP2350;
with Keel.Time;              use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Device;            use Keel.Device;
with Keel.Device.MPU6050;    use Keel.Device.MPU6050;
with Keel.Device.MPU6050.I2C;
with Keel.Device.DS18B20.One_Wire;
with Keel.Device.WS2812.LED_Strip;
with Rig;

procedure Sensors is
   package IMU renames Keel.Device.MPU6050.I2C;
   package Probe renames Keel.Device.DS18B20.One_Wire;
   package Strips renames Keel.Device.WS2812.LED_Strip;

   function Img (V : Integer) return String is
      S : constant String := V'Image;
   begin
      return (if V < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   Result : Keel.Status;
   Stat, T_Stat : Status;
   R : Reading;
   Centi : Integer := 0;
   Lit : Natural;
   Next : Time;
   Tick : Natural := 0;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Result);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PIO.RP2350.Enable (0);
   Keel.PIO.RP2350.Enable (1);

   Keel.Bus.I2C.RP2350.Open
     (Rig.I2C0, SDA => Rig.SDA, SCL => Rig.SCL, Rate => 400_000,
      Result => Result);
   Keel.Trace.Put_Line ("I2C0: " & Result'Image);
   Rig.IMU_Device.Open ((Device_Address => Default_I2C_Address), Stat);
   IMU.Open (Rig.IMU, Stat);
   Keel.Trace.Put_Line ("MPU-6050: " & Stat'Image);

   Rig.Wire_Bus.Open (Rig.One_Wire, Positive (Sys_Frequency), Result);
   Rig.Host.Open (Stat);
   Probe.Open_First (Rig.Thermo, Stat);
   Keel.Trace.Put_Line
     ("DS18B20: " & Stat'Image & " "
      & Keel.OneWire.Status'Image (Probe.Last_Error (Rig.Thermo)));

   Rig.Pixels.Open (Rig.Chain, Positive (Sys_Frequency), Result);
   Rig.Chain_Port.Open (Stat);
   --  At 32 of 255 a fully lit red pixel draws about 2 mA
   Strips.Set_Brightness (Rig.LEDs, 32);
   Keel.Trace.Put_Line ("WS2812: " & Result'Image);

   if Probe.Is_Open (Rig.Thermo) then
      Probe.Start_Conversion (Rig.Thermo, T_Stat);
   end if;
   Next := Keel.Time.Bare.Clock;
   loop
      IMU.Read (Rig.IMU, R, Stat);
      if Probe.Is_Open (Rig.Thermo) and then Tick mod 2 = 1 then
         Probe.Read_Temperature (Rig.Thermo, Centi, T_Stat);
         Probe.Start_Conversion (Rig.Thermo, T_Stat);
      end if;
      Keel.Trace.Put_Line
        ("a " & Img (R.Acceleration.X) & " " & Img (R.Acceleration.Y)
         & " " & Img (R.Acceleration.Z) & " mg, g "
         & Img (R.Rotation.X / 1_000) & " "
         & Img (R.Rotation.Y / 1_000) & " "
         & Img (R.Rotation.Z / 1_000) & " dps, MPU "
         & Img (R.Temperature) & " cC, DS18B20 " & Img (Centi)
         & " cC, " & Stat'Image);

      --  1 g of tilt along X lights all 8
      Lit := Natural'Min (8, abs R.Acceleration.X / 125);
      Strips.Clear (Rig.LEDs);
      for P in 1 .. Lit loop
         Strips.Set_Pixel
           (Rig.LEDs, P,
            (if R.Acceleration.X >= 0 then (255, 0, 0) else (0, 0, 255)));
      end loop;
      Strips.Update (Rig.LEDs, Stat);

      Tick := Tick + 1;
      Next := Next + Milliseconds (500);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end Sensors;
