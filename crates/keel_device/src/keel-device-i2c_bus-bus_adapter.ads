--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.I2C_Bus.Bus_Adapter (experimental): an I2C_Handle on any
--  bus that matches Keel.Bus.I2C.Controller_Signature: a chip's
--  controller (Keel.Bus.I2C.RP2350, Keel.Bus.I2C.STM32G4) or the
--  host's fake (Keel.Bus.I2C.Fake). The device borrows the bus;
--  several devices share one, each with its own address. Open is
--  I2cDevice.Create; Close forgets the settings.
--
--  Not tasking-safe: the bus, and every device on it, belong to one
--  task. The bus must outlive its devices.
with Keel.Bus.I2C;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Device.I2C_Bus.Bus_Adapter
  with SPARK_Mode => Off
is
   type Device (Port : not null access Bus.Controller) is
     new I2C_Handle with private;

   --  In_Use: the device was already opened
   procedure Open
     (D : in out Device;
      Want : Settings;
      Stat : out Keel.Device.Status);

   procedure Close (D : in out Device);

   overriding procedure Write
     (D : in out Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status);
   overriding procedure Read
     (D : in out Device;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status);
   overriding procedure Write_Read
     (D : in out Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status);
private
   type Device (Port : not null access Bus.Controller) is
     new I2C_Handle with null record;
end Keel.Device.I2C_Bus.Bus_Adapter;
