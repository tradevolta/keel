--  SPDX-License-Identifier: Apache-2.0
--  Temperature, pressure and humidity from a BME280 on I2C0 (SDA
--  GP4, SCL GP5), in forced mode: one measurement on request, every
--  two seconds.
with Keel;                use type Keel.Status;
with Keel.Bus.I2C;        use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350; use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers;        use Keel.Drivers;
with Keel.Drivers.BME280; use Keel.Drivers.BME280;
with Keel.Drivers.BME280.I2C;
with Keel.GPIO.RP2350;
with Keel.Time;           use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure BME280_Read is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package BME is new Keel.Drivers.BME280.I2C (Port);

   Bus    : Controller (I2C0);
   Sensor : BME.Device;
   Result : Keel.Status;
   Stat   : Reading_Status;
   R      : Reading;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Result);

   --  Reads the chip id and the calibration; Wrong_Chip if it's a BMP280
   BME.Initialize (Sensor, Bus, Stat, Addr => Default_Address);
   Keel.Trace.Put_Line ("BME280: " & Stat'Image);

   loop
      BME.Start (Sensor, Bus, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Microseconds (Measure_Time));
      BME.Collect (Sensor, Bus, R, Stat);
      if Stat = Ok then
         Keel.Trace.Put_Line
           ("T" & R.Centi_C'Image & " cC, P" & R.Pascals'Image
            & " Pa, RH" & R.Centi_RH'Image & " c%");
      else
         Keel.Trace.Put_Line ("BME280: " & Stat'Image & ", bus "
                              & BME.Last_Bus_Status (Sensor)'Image);
      end if;
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Milliseconds (2_000));
   end loop;
end BME280_Read;
