--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.SPI_Bus (experimental): a device on an SPI bus, after
--  nanoFramework's System.Device.Spi. Settings is
--  SpiConnectionSettings (chip select line, mode, clock, data bits,
--  chip select polarity, bit order); SPI_Handle is SpiDevice, with
--  Read, Write and TransferFullDuplex. Each transfer takes the bus,
--  drives the device's chip select, and gives the bus back, as
--  SpiDevice does. The generic child Bus_Adapter makes one from any
--  device that matches Keel.Bus.SPI.Device_Signature.
--
--  Keel's SPI buses send 8-bit frames, most significant bit first,
--  with an active-low chip select: other settings are Not_Supported.
--  The chip select pin, mode and clock are given to the chip's bus
--  when its device is attached (To_Bus_Settings gives what Attach
--  wants); Settings records them for the binding.
with Keel.DMA;
with Keel.GPIO;
with Keel.Bus.SPI;

package Keel.Device.SPI_Bus
  with SPARK_Mode => Off
is
   use type Keel.GPIO.Level;

   subtype Byte is Keel.Bus.SPI.Byte;
   subtype Byte_Array is Keel.Bus.SPI.Byte_Array;

   --  SpiMode: CPOL is high in modes 2 and 3, CPHA set in 1 and 3
   type Clock_Mode is (Mode0, Mode1, Mode2, Mode3);

   --  DataFlow
   type Bit_Order is (Msb_First, Lsb_First);

   type Settings is record
      Chip_Select_Line : Pin_Number := 0;
      Mode : Clock_Mode := Mode0;
      Clock_Frequency : Keel.Bus.SPI.Bit_Rate :=
        1_000_000;
      Data_Bit_Length : Positive := 8;
      Chip_Select_Active : Pin_Value := Keel.GPIO.Low;
      Ordering : Bit_Order := Msb_First;
   end record;

   --  What Keel's buses can do
   function Is_Supported (S : Settings) return Boolean is
     (S.Data_Bit_Length = 8
      and then S.Chip_Select_Active = Keel.GPIO.Low
      and then S.Ordering = Msb_First);

   --  The settings a chip's Attach wants for S
   function To_Bus_Settings
     (S : Settings) return Keel.Bus.SPI.Settings
   is ((Mode => Keel.Bus.SPI.Clock_Mode (Clock_Mode'Pos (S.Mode)),
        Max_Rate => S.Clock_Frequency));

   type SPI_Handle is abstract tagged limited private;

   --  Send Data; what comes back is dropped
   procedure Write
     (D : in out SPI_Handle;
      Data : Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Fill Data, sending zeros
   procedure Read
     (D : in out SPI_Handle;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Send Write_Buffer and fill Read_Buffer at the same time; the
   --  two have the same length, or Invalid_Config
   procedure Transfer
     (D : in out SPI_Handle;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Hold the chip select: take the bus for this device, drive its
   --  chip select and keep both until Release, so several transfers
   --  make one transaction, as a driver that frames a command and
   --  its data needs (ST7789, MCP2515). While held, Write, Read and
   --  Transfer neither take nor give back the bus. In_Use: this
   --  device already holds it, or another one does. Not_Supported:
   --  the bus under this handle can't hold (the default).
   procedure Acquire
     (D : in out SPI_Handle; Stat : out Keel.Device.Status);
   --  Give the chip select and the bus back. Not_Supported: not
   --  held by this device.
   procedure Release
     (D : in out SPI_Handle; Stat : out Keel.Device.Status);
   function Is_Held (D : SPI_Handle'Class) return Boolean;

   --  The DMA stream, while held: start the DMA sending Count 16-bit
   --  frames from From, most significant bit first, and return at
   --  once; Finish_Stream waits for the last frame to leave and
   --  gives the receipt for From. Not_Supported: the bus has no DMA
   --  stream (the default), or the transfer can't be streamed.
   --  Invalid_Config: not held, or already streaming.
   procedure Start_Stream
     (D : in out SPI_Handle;
      From : Keel.DMA.Region;
      Count : Positive;
      Stat : out Keel.Device.Status);
   procedure Finish_Stream
     (D : in out SPI_Handle;
      Done : out Keel.DMA.Receipt;
      Stat : out Keel.Device.Status);
   function Is_Streaming (D : SPI_Handle'Class) return Boolean;

   procedure Write_Byte
     (D : in out SPI_Handle'Class; Value : Byte;
      Stat : out Keel.Device.Status);
   procedure Read_Byte
     (D : in out SPI_Handle'Class; Value : out Byte;
      Stat : out Keel.Device.Status);

   function Settings_Of
     (D : SPI_Handle'Class) return Settings;
   function Is_Open (D : SPI_Handle'Class) return Boolean;

private
   type SPI_Handle is abstract tagged limited record
      Config : Settings;
      Opened : Boolean := False;
      Held : Boolean := False;
      Streaming : Boolean := False;
   end record;
end Keel.Device.SPI_Bus;
