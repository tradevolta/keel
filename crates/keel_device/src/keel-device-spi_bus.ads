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
   end record;
end Keel.Device.SPI_Bus;
