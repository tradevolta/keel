--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W's I2C0 and the four devices on it, at library level
--  (a tagged type derived inside a subprogram would need dynamic
--  code, which the light runtime forbids): SDA on GP4, SCL on GP5,
--  one Keel.Device.I2C_Bus handle per chip: an SHT4x at 0x44, a
--  VEML7700 at 0x10, an INA219 at 0x40 and a 24LC32A at 0x50.
with Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;
with Keel.Time;
with Keel.Time.Bare;
with Keel.Device.I2C_Bus.Bus_Adapter;
with Keel.Device.SHT4x.I2C;
with Keel.Device.VEML7700.I2C;
with Keel.Device.INA219.I2C;
with Keel.Device.EEPROM_24LC;
with Keel.Device.EEPROM_24LC.I2C;

package Rig is
   package Port is new Keel.Bus.I2C.Controller_Signature
     (Keel.Bus.I2C.RP2350.Controller, Keel.Bus.I2C.RP2350.Write,
      Keel.Bus.I2C.RP2350.Read, Keel.Bus.I2C.RP2350.Write_Read);
   package On_I2C is new Keel.Device.I2C_Bus.Bus_Adapter (Port);

   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package EEPROM is new Keel.Device.EEPROM_24LC.I2C
     (Timer, Keel.Device.EEPROM_24LC.Part_24LC32A.Size,
      Keel.Device.EEPROM_24LC.Part_24LC32A.Page);

   SDA : constant := 4;
   SCL : constant := 5;

   I2C0 : aliased Keel.Bus.I2C.RP2350.Controller
     (Keel.Bus.I2C.RP2350.I2C0);

   Humid_Device : aliased On_I2C.Device (I2C0'Access);
   Humid : Keel.Device.SHT4x.I2C.Sensor (Humid_Device'Access);

   Light_Device : aliased On_I2C.Device (I2C0'Access);
   Light : Keel.Device.VEML7700.I2C.Sensor (Light_Device'Access);

   Power_Device : aliased On_I2C.Device (I2C0'Access);
   Power : Keel.Device.INA219.I2C.Sensor (Power_Device'Access);

   Memory_Device : aliased On_I2C.Device (I2C0'Access);
   Memory : EEPROM.Memory (Memory_Device'Access);
end Rig;
