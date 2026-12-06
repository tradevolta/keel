--  SPDX-License-Identifier: Apache-2.0
--  Temperature and humidity from an SHT40/41/45 on I2C0 (SDA GP4,
--  SCL GP5). Every reply is checked against its CRC.
with Keel;                use type Keel.Status;
with Keel.Bus.I2C;        use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350; use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers;        use Keel.Drivers;
with Keel.Drivers.SHT4x;
with Keel.GPIO.RP2350;
with Keel.Time;           use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure SHT4x_Read is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package SHT is new Keel.Drivers.SHT4x (Port);

   Bus    : Controller (I2C0);
   Sensor : SHT.Device;
   Result : Keel.Status;
   Stat   : Reading_Status;
   T      : SHT.Centi_Celsius;
   RH     : SHT.Centi_Percent;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Result);

   loop
      SHT.Start (Sensor, Bus, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Microseconds (SHT.Measure_Time));
      SHT.Collect (Sensor, Bus, T, RH, Stat);
      Keel.Trace.Put_Line ("SHT4x: " & Stat'Image & ", T" & T'Image
                           & " cC, RH" & RH'Image & " c%");
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Milliseconds (1_000));
   end loop;
end SHT4x_Read;
