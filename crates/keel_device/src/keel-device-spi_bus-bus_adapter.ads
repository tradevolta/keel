with Keel.DMA;
--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.SPI_Bus.Bus_Adapter (experimental): an SPI_Handle on any
--  device that matches Keel.Bus.SPI.Device_Signature: a chip's
--  (Keel.Bus.SPI.RP2350.Device, Keel.Bus.SPI.STM32G4) or the host's
--  fake (Keel.Bus.SPI.Fake.Device), attached to its bus beforehand
--  with To_Bus_Settings. Each transfer is an Acquire, the bytes and
--  a Release, so the chip select frames it; In_Use if another device
--  holds the bus.
with Keel.Bus.SPI;

generic
   with package Bus is new Keel.Bus.SPI.Device_Signature (<>);
package Keel.Device.SPI_Bus.Bus_Adapter
  with SPARK_Mode => Off
is
   type Device (Port : not null access Bus.Device) is
     new SPI_Handle with private;

   --  In_Use: already opened. Not_Supported: not Is_Supported.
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
   overriding procedure Transfer
     (D : in out Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status);
   --  Hold and release the chip select through the bus's own
   --  Acquire and Release
   overriding procedure Acquire
     (D : in out Device; Stat : out Keel.Device.Status);
   overriding procedure Release
     (D : in out Device; Stat : out Keel.Device.Status);

   --  The bus's DMA stream
   overriding procedure Start_Stream
     (D : in out Device;
      From : Keel.DMA.Region;
      Count : Positive;
      Stat : out Keel.Device.Status);
   overriding procedure Finish_Stream
     (D : in out Device;
      Done : out Keel.DMA.Receipt;
      Stat : out Keel.Device.Status);

private
   type Device (Port : not null access Bus.Device) is
     new SPI_Handle with null record;
end Keel.Device.SPI_Bus.Bus_Adapter;
