--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.I2c (experimental): a device on an I2C bus, after
--  nanoFramework's System.Device.I2c. Connection_Settings is
--  I2cConnectionSettings; I2c_Device is I2cDevice, with Read, Write
--  and WriteRead. A binding (Keel.Device.Bmxx80.Bme280, ...) takes an
--  I2c_Device'Class and never names a chip; the generic child
--  Bus_Adapter makes one from any bus that matches
--  Keel.Bus.I2C.Controller_Signature.
--
--  Every call reports a Keel.Device.Status instead of raising, as
--  I2cTransferResult does: Ok is FullTransfer; Io_Error is any bus
--  failure, with the bus's own result in Last_Bus_Status (No_Device
--  is SlaveAddressNotAcknowledged). The bus speed belongs to the bus
--  (its Open), not to the device. A transfer holds 1 to 255 bytes;
--  a Write_Read at most 255 in all. Anything else is Invalid_Config.
with Keel.Bus.I2C;

package Keel.Device.I2c
  with SPARK_Mode => Off
is
   subtype Byte is Keel.Bus.I2C.Byte;
   subtype Byte_Array is Keel.Bus.I2C.Byte_Array;

   Max_Transfer : constant := Keel.Bus.I2C.Max_Transfer;

   --  I2cConnectionSettings: the device's 7-bit address
   type Connection_Settings is record
      Device_Address : Keel.Bus.I2C.Device_Address := 16#08#;
   end record;

   function Valid_Length (N : Natural) return Boolean is
     (N in 1 .. Max_Transfer);

   type I2c_Device is abstract tagged limited private;

   --  Send Data to the device
   procedure Write
     (D : in out I2c_Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Fill Data from the device
   procedure Read
     (D : in out I2c_Device;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  Send Write_Buffer, a repeated START, then fill Read_Buffer:
   --  a register read
   procedure Write_Read
     (D : in out I2c_Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status) is abstract;

   --  WriteByte and ReadByte
   procedure Write_Byte
     (D : in out I2c_Device'Class; Value : Byte;
      Stat : out Keel.Device.Status);
   procedure Read_Byte
     (D : in out I2c_Device'Class; Value : out Byte;
      Stat : out Keel.Device.Status);

   --  ConnectionSettings
   function Get_Connection_Settings
     (D : I2c_Device'Class) return Connection_Settings;
   function Is_Open (D : I2c_Device'Class) return Boolean;
   --  The bus result behind the last Io_Error
   function Last_Bus_Status
     (D : I2c_Device'Class) return Keel.Bus.I2C.Status;

private
   type I2c_Device is abstract tagged limited record
      Settings : Connection_Settings;
      Opened : Boolean := False;
      Last_Bus : Keel.Bus.I2C.Status := Keel.Bus.I2C.Ok;
   end record;
end Keel.Device.I2c;
