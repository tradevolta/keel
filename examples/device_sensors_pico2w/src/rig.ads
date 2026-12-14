--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W's buses and the three devices on them, at library
--  level (a tagged type derived inside a subprogram would need
--  dynamic code, which the light runtime forbids): I2C0 on GP4 (SDA)
--  and GP5 (SCL) with the MPU-6050 at 0x68; a 1-Wire bus on GP22 in
--  PIO0's state machine 0 with the DS18B20; and 8 WS2812 LEDs on GP21
--  from PIO1's state machine 0 (two blocks, so each program has a
--  block's instruction memory to itself).
with Keel;
with Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;
with Keel.Drivers.WS2812;
with Keel.OneWire;
with Keel.OneWire.RP2350;
with Keel.PIO.RP2350.WS2812;
with Keel.Device.I2C_Bus.Bus_Adapter;
with Keel.Device.One_Wire_Bus.Bus_Adapter;
with Keel.Device.MPU6050.I2C;
with Keel.Device.DS18B20.One_Wire;
with Keel.Device.WS2812.LED_Strip;
with Keel.Device.WS2812.LED_Strip.Bus_Adapter;

package Rig is
   package Pixels renames Keel.PIO.RP2350.WS2812;
   package Wire_Bus renames Keel.OneWire.RP2350;

   --  I2C0 as a Keel.Device.I2C_Bus
   package Port is new Keel.Bus.I2C.Controller_Signature
     (Keel.Bus.I2C.RP2350.Controller, Keel.Bus.I2C.RP2350.Write,
      Keel.Bus.I2C.RP2350.Read, Keel.Bus.I2C.RP2350.Write_Read);
   package On_I2C is new Keel.Device.I2C_Bus.Bus_Adapter (Port);

   --  The PIO 1-Wire bus as a Keel.Device.One_Wire_Bus
   package Wire is new Keel.OneWire.Bus_Signature
     (Wire_Bus.Bus, Wire_Bus.Reset, Wire_Bus.Touch);
   package On_Wire is new Keel.Device.One_Wire_Bus.Bus_Adapter (Wire);

   --  The PIO WS2812 transport as a Keel.Device.WS2812 transport
   procedure Put
     (S : in out Pixels.Strip; Pixel : Keel.Drivers.WS2812.Pixel_Bits;
      Stat : out Keel.Status);
   procedure Latch (S : in out Pixels.Strip; Stat : out Keel.Status);
   package Transport is new Keel.Drivers.WS2812.Strip_Signature
     (Pixels.Strip, Put, Latch);
   package On_Strip is
     new Keel.Device.WS2812.LED_Strip.Bus_Adapter (Transport);

   SDA : constant := 4;
   SCL : constant := 5;

   I2C0 : aliased Keel.Bus.I2C.RP2350.Controller
     (Keel.Bus.I2C.RP2350.I2C0);
   IMU_Device : aliased On_I2C.Device (I2C0'Access);
   IMU : Keel.Device.MPU6050.I2C.Sensor (IMU_Device'Access);

   One_Wire : aliased Wire_Bus.Bus (B => 0, M => 0, Pin => 22);
   Host : aliased On_Wire.Host (One_Wire'Access);
   Thermo : Keel.Device.DS18B20.One_Wire.Sensor (Host'Access);

   Chain : aliased Pixels.Strip (B => 1, M => 0, Pin => 21);
   Chain_Port : aliased On_Strip.Port (Chain'Access);
   LEDs : Keel.Device.WS2812.LED_Strip.Strip (Chain_Port'Access, 8);
end Rig;
