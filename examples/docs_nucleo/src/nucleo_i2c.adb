--  SPDX-License-Identifier: Apache-2.0
--  Scan I2C1 on the Arduino pins D14 (SDA, PB9) and D15 (SCL, PB8),
--  then read a BME280. The same driver code as on the Pico 2 W: only
--  the controller differs.
with Keel;                 use type Keel.Status;
with Keel.Bus.I2C;         use Keel.Bus.I2C;
with Keel.Bus.I2C.Registers;
with Keel.Bus.I2C.STM32G4; use Keel.Bus.I2C.STM32G4;
with Keel.Clock;
with Keel.Clock.STM32G4;   use Keel.Clock.STM32G4;
with Keel.Drivers;         use Keel.Drivers;
with Keel.Drivers.BME280;  use Keel.Drivers.BME280;
with Keel.Drivers.BME280.I2C;
with Keel.Time;            use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Nucleo_I2C is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.STM32G4.Write, Keel.Bus.I2C.STM32G4.Read,
      Keel.Bus.I2C.STM32G4.Write_Read);
   package Regs is new Keel.Bus.I2C.Registers (Port);
   package BME is new Keel.Drivers.BME280.I2C (Port);

   Bus    : Controller (I2C1);
   Sensor : BME.Device;
   Result : Keel.Status;
   Setup  : Keel.Clock.PLL_Config;
   Found  : Boolean;
   Seen   : Regs.Presence;
   Count  : Natural;
   Stat   : Keel.Bus.I2C.Status;
   RStat  : Reading_Status;
   R      : Reading;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Result);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   Open (Bus, Rate => 400_000, Result => Result);
   Keel.Trace.Put_Line ("I2C1: " & Result'Image);
   Regs.Scan (Bus, Seen, Count, Stat);
   Keel.Trace.Put_Line ("scan: " & Stat'Image & "," & Count'Image
                        & " devices");

   BME.Initialize (Sensor, Bus, RStat);
   loop
      BME.Start (Sensor, Bus, RStat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Microseconds (Measure_Time));
      BME.Collect (Sensor, Bus, R, RStat);
      Keel.Trace.Put_Line ("BME280: " & RStat'Image & ", T"
                           & R.Centi_C'Image & " cC");
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Milliseconds (2_000));
   end loop;
end Nucleo_I2C;
