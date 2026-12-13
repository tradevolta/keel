--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Spi.Bus_Adapter (experimental): a Spi_Device on any
--  device that matches Keel.Bus.SPI.Device_Signature: a chip's
--  (Keel.Bus.SPI.RP2350.Device, Keel.Bus.SPI.STM32G4) or the host's
--  fake (Keel.Bus.SPI.Fake.Device), attached to its bus beforehand
--  with To_Bus_Settings. Each transfer is an Acquire, the bytes and
--  a Release, so the chip select frames it; In_Use if another device
--  holds the bus.
with Keel.Bus.SPI;

generic
   with package Bus is new Keel.Bus.SPI.Device_Signature (<>);
package Keel.Device.Spi.Bus_Adapter
  with SPARK_Mode => Off
is
   type Device (Port : not null access Bus.Device) is
     new Spi_Device with private;

   --  In_Use: already created. Not_Supported: not Is_Supported.
   procedure Create
     (D : in out Device;
      Settings : Connection_Settings;
      Stat : out Keel.Device.Status);

   procedure Dispose (D : in out Device);

   overriding procedure Write
     (D : in out Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status);
   overriding procedure Read
     (D : in out Device;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status);
   overriding procedure Transfer_Full_Duplex
     (D : in out Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status);
private
   type Device (Port : not null access Bus.Device) is
     new Spi_Device with null record;
end Keel.Device.Spi.Bus_Adapter;
