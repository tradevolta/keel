--  SPDX-License-Identifier: Apache-2.0
--  Test a sensor driver with no sensor: Keel.Bus.I2C.Fake holds a
--  register file at the INA219's address, the test puts a reading in
--  it, and the driver reads it back over the fake bus.
with Ada.Text_IO;         use Ada.Text_IO;
with Keel;                use type Keel.Status;
with Keel.Bus.I2C;        use Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Bus.I2C.Registers;
with Keel.Drivers.INA219;

procedure Host_Fake_I2C is
   package Fake renames Keel.Bus.I2C.Fake;
   package Regs is new Keel.Bus.I2C.Registers (Fake.Signature);
   package Meter is new Keel.Drivers.INA219
     (Fake.Controller, Regs.Read_Word, Regs.Write_Word);

   Bus  : Fake.Controller;
   Stat : Keel.Status;
   uA   : Integer;
   Seen : Regs.Presence;
   N    : Natural;
   BS   : Keel.Bus.I2C.Status;
begin
   Fake.Reset_Bus;
   Fake.Open (Bus, 400_000);
   Fake.Attach_Registers (Meter.Default_Address);

   Regs.Scan (Bus, Seen, N, BS);
   Put_Line ("scan found" & N'Image & " device(s): " & BS'Image);

   Meter.Calibrate (Bus, Meter.Calibration_For (100, 100), Stat);
   Put_Line ("calibration register: " & Fake.Peek (16#40#, 16#05#)'Image
             & Fake.Peek (16#40#, 16#06#)'Image);

   Fake.Poke (16#40#, Meter.Current, [16#01#, 16#F4#]);   --  500 counts
   Meter.Read_Current (Bus, 100, uA, Stat);
   Put_Line ("current: " & Stat'Image & "," & uA'Image & " uA");
   pragma Assert (Stat = Keel.Ok and then uA = 50_000);
   Put_Line ("transfers logged:" & Fake.Log_Length'Image & " (the log keeps 64)");
end Host_Fake_I2C;
