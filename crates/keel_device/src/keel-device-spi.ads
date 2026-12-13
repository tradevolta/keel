--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Spi (experimental): a device on an SPI bus, after
--  nanoFramework's System.Device.Spi. Connection_Settings is
--  SpiConnectionSettings (chip select line, mode, clock, data bits,
--  chip select polarity, bit order); Spi_Device is SpiDevice, with
--  Read, Write and TransferFullDuplex. Each transfer takes the bus,
--  drives the device's chip select, and gives the bus back, as
--  SpiDevice does. The generic child Bus_Adapter makes one from any
--  device that matches Keel.Bus.SPI.Device_Signature.
--
--  Keel's SPI buses send 8-bit frames, most significant bit first,
--  with an active-low chip select: other settings are Not_Supported.
--  The chip select pin, mode and clock are given to the chip's bus
--  when its device is attached (To_Bus_Settings gives what Attach
--  wants); Connection_Settings records them for the binding.
with Keel.GPIO;
with Keel.Bus.SPI;

package Keel.Device.Spi
  with SPARK_Mode => Off
is
   use type Keel.GPIO.Level;

   subtype Byte is Keel.Bus.SPI.Byte;
   subtype Byte_Array is Keel.Bus.SPI.Byte_Array;

   --  SpiMode: CPOL is high in modes 2 and 3, CPHA set in 1 and 3
   type Spi_Mode is (Mode0, Mode1, Mode2, Mode3);

   --  DataFlow
   type Bit_Order is (Msb_First, Lsb_First);

   type Connection_Settings is record
      Chip_Select_Line : Pin_Number := 0;
      Mode : Spi_Mode := Mode0;
      Clock_Frequency : Keel.Bus.SPI.Bit_Rate :=
        1_000_000;
      Data_Bit_Length : Positive := 8;
      Chip_Select_Line_Active_State : Pin_Value := Keel.GPIO.Low;
      Data_Flow : Bit_Order := Msb_First;
   end record;

   --  What Keel's buses can do
   function Is_Supported (S : Connection_Settings) return Boolean is
     (S.Data_Bit_Length = 8
      and then S.Chip_Select_Line_Active_State = Keel.GPIO.Low
      and then S.Data_Flow = Msb_First);

   --  The settings a chip's Attach wants for S
   function To_Bus_Settings
     (S : Connection_Settings) return Keel.Bus.SPI.Settings
   is ((Mode => Keel.Bus.SPI.Clock_Mode (Spi_Mode'Pos (S.Mode)),
        Max_Rate => S.Clock_Frequency));

   type Spi_Device is abstract tagged limited private;

   --  Send Data; what comes back is dropped
   procedure Write
     (D : in out Spi_Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Fill Data, sending zeros
   procedure Read
     (D : in out Spi_Device;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Send Write_Buffer and fill Read_Buffer at the same time; the
   --  two have the same length, or Invalid_Config
   procedure Transfer_Full_Duplex
     (D : in out Spi_Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   procedure Write_Byte
     (D : in out Spi_Device'Class; Value : Byte;
      Stat : out Keel.Device.Status);
   procedure Read_Byte
     (D : in out Spi_Device'Class; Value : out Byte;
      Stat : out Keel.Device.Status);

   function Get_Connection_Settings
     (D : Spi_Device'Class) return Connection_Settings;
   function Is_Open (D : Spi_Device'Class) return Boolean;

private
   type Spi_Device is abstract tagged limited record
      Settings : Connection_Settings;
      Opened : Boolean := False;
   end record;
end Keel.Device.Spi;
