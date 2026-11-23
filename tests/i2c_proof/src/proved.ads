--  SPDX-License-Identifier: Apache-2.0
--  Everything Vol 2 Chapter 1 proves, instantiated over the stub bus
with Keel.Bus.I2C.Clear;
with Keel.Bus.I2C.Registers;
with Keel.Drivers.BME280.I2C;
with Keel.Drivers.INA219;
with Keel.Drivers.SHT4x;
with Keel.Drivers.SSD1306;
with Keel.Drivers.VEML7700.I2C;
with Stub_Bus;
with Stub_Pins;

package Proved
  with SPARK_Mode
is
   procedure Clear is new Keel.Bus.I2C.Clear
     (Stub_Pins.Pull_SCL, Stub_Pins.Pull_SDA, Stub_Pins.SCL_High,
      Stub_Pins.SDA_High, Stub_Pins.Wait_Half);
   package Regs is new Keel.Bus.I2C.Registers (Stub_Bus.Sig);
   package SHT is new Keel.Drivers.SHT4x (Stub_Bus.Sig);
   package BME is new Keel.Drivers.BME280.I2C (Stub_Bus.Sig);
   package Power is new Keel.Drivers.INA219
     (Stub_Bus.Controller, Regs.Read_Word, Regs.Write_Word);
   package OLED is new Keel.Drivers.SSD1306 (Stub_Bus.Sig);
   package VEML is new Keel.Drivers.VEML7700.I2C (Stub_Bus.Sig);
end Proved;
