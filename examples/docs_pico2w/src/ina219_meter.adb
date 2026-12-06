--  SPDX-License-Identifier: Apache-2.0
--  Current, bus voltage and power from an INA219 breakout (0.1 ohm
--  shunt) on I2C0 (SDA GP4, SCL GP5). The INA219 driver takes any
--  16-bit register bus; Keel.Bus.I2C.Registers provides one.
with Keel;                use type Keel.Status;
with Keel.Bus.I2C;        use Keel.Bus.I2C;
with Keel.Bus.I2C.Registers;
with Keel.Bus.I2C.RP2350; use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers.INA219;
with Keel.GPIO.RP2350;
with Keel.Time;           use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure INA219_Meter is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package Regs is new Keel.Bus.I2C.Registers (Port);
   package Meter is new Keel.Drivers.INA219
     (Controller, Regs.Read_Word, Regs.Write_Word);

   Shunt : constant := 100;   --  milliohms
   LSB   : constant := 100;   --  microamps a count

   Bus   : Controller (I2C0);
   Stat  : Keel.Status;
   uA    : Integer;
   mV    : Natural;
   uW    : Natural;
   Fresh : Boolean;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Stat);

   Meter.Configure (Bus, (others => <>), Stat);   --  32 V, 320 mV, 12 bits
   Meter.Calibrate (Bus, Meter.Calibration_For (LSB, Shunt), Stat);
   Keel.Trace.Put_Line ("INA219: " & Stat'Image);

   loop
      Meter.Read_Current (Bus, LSB, uA, Stat);
      Meter.Read_Bus (Bus, mV, Fresh, Stat);
      Meter.Read_Power (Bus, LSB, uW, Stat);
      Keel.Trace.Put_Line (Integer'Image (uA / 1_000) & " mA,"
                           & mV'Image & " mV," & uW'Image & " uW");
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Milliseconds (500));
   end loop;
end INA219_Meter;
