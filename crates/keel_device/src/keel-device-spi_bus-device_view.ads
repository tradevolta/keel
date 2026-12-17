--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.SPI_Bus.Device_View (experimental): an SPI_Handle seen
--  as a Keel.Bus.SPI device, so the drivers in keel_drivers that are
--  generics over Keel.Bus.SPI.Device_Signature (ST7789, MCP2515) run
--  on a device handle unchanged: their logic is reused, not
--  rewritten. Signature is that view; a binding instantiates its
--  driver with it and passes the handle as the "device".
--
--  Acquire and Release are the handle's chip-select hold; a handle
--  whose bus can't hold answers Not_Supported, and one that isn't
--  open answers Timeout, which the drivers read as "not there".
--  Write and Exchange drop what comes back: the signature has no
--  status for them.
with Keel.Bus.SPI;
with Keel.DMA;

package Keel.Device.SPI_Bus.Device_View
  with SPARK_Mode => Off
is
   procedure Acquire
     (D : in out SPI_Handle'Class; Stat : out Keel.Status);
   procedure Release (D : in out SPI_Handle'Class);
   procedure Write (D : in out SPI_Handle'Class; Data : Byte_Array);
   procedure Exchange
     (D : in out SPI_Handle'Class; Data : in out Byte_Array);
   procedure Start_Stream
     (D     : in out SPI_Handle'Class;
      From  : Keel.DMA.Region;
      Count : Positive;
      Stat  : out Keel.Status);
   procedure Finish_Stream
     (D : in out SPI_Handle'Class; Done : out Keel.DMA.Receipt);

   package Signature is new Keel.Bus.SPI.Device_Signature
     (SPI_Handle'Class, Acquire, Release, Write, Exchange,
      Start_Stream, Finish_Stream);
end Keel.Device.SPI_Bus.Device_View;
