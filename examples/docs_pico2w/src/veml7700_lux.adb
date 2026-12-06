--  SPDX-License-Identifier: Apache-2.0
--  Ambient light in lux from a VEML7700 on I2C0 (SDA GP4, SCL GP5).
--  The driver picks the gain and the integration time itself: each
--  Step takes one reading and either finishes or changes range.
with Keel;                  use type Keel.Status;
with Keel.Bus.I2C;          use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;   use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers;          use Keel.Drivers;
with Keel.Drivers.VEML7700; use Keel.Drivers.VEML7700;
with Keel.Drivers.VEML7700.I2C;
with Keel.GPIO.RP2350;
with Keel.Time;             use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure VEML7700_Lux is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package Light is new Keel.Drivers.VEML7700.I2C (Port);

   Bus    : Controller (I2C0);
   Sensor : Light.Device;
   Result : Keel.Status;
   Stat   : Reading_Status;
   Lux    : Milli_Lux;
   Counts : Count;
   Done   : Boolean;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Result);
   Light.Initialize (Sensor, Bus, Stat);
   Keel.Trace.Put_Line ("VEML7700: " & Stat'Image);

   loop
      loop   --  at most Light.Max_Steps steps
         Keel.Time.Bare.Wait_Until
           (Keel.Time.Bare.Clock + Microseconds (Light.Wait_Us (Sensor)));
         Light.Step (Sensor, Bus, Lux, Counts, Done, Stat);
         exit when Done;
      end loop;
      Keel.Trace.Put_Line ("light: " & Stat'Image & "," & Lux'Image
                           & " mlx (" & Counts'Image & " counts)");
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Milliseconds (1_000));
   end loop;
end VEML7700_Lux;
