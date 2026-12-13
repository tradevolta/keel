--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W's I2C0 on GP4 (SDA) and GP5 (SCL), and the two
--  devices on it, at library level: the screen's 1 KiB frame buffer
--  stays off the stack.
with Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;
with Keel.Device.I2c.Bus_Adapter;
with Keel.Device.Bmxx80.Bme280;
with Keel.Device.Ssd13xx.Ssd1306;

package Rig is
   package Port is new Keel.Bus.I2C.Controller_Signature
     (Keel.Bus.I2C.RP2350.Controller, Keel.Bus.I2C.RP2350.Write,
      Keel.Bus.I2C.RP2350.Read, Keel.Bus.I2C.RP2350.Write_Read);
   package On_Bus is new Keel.Device.I2c.Bus_Adapter (Port);

   SDA : constant := 4;
   SCL : constant := 5;

   Bus : aliased Keel.Bus.I2C.RP2350.Controller
     (Keel.Bus.I2C.RP2350.I2C0);
   Sensor_Device : aliased On_Bus.Device (Bus'Access);
   Screen_Device : aliased On_Bus.Device (Bus'Access);

   Sensor : Keel.Device.Bmxx80.Bme280.Sensor (Sensor_Device'Access);
   Screen : Keel.Device.Ssd13xx.Ssd1306.Screen (Screen_Device'Access);
end Rig;
