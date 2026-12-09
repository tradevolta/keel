--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.I2C.Device: one target on an I2C bus, after .NET
--  nanoFramework's I2cDevice. The handle borrows the bus and fixes the
--  7-bit address once, so a driver never repeats the address on every
--  transfer. The bus and the handle belong to one task until a bus
--  manager arrives.
with Keel.Bus.I2C;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Bus.I2C.Device
  with SPARK_Mode
is
   --  A borrowed bus and one address. Port must outlive the handle;
   --  Addr is a normal 7-bit device address (0x08 .. 0x77).
   type Device
     (Port : not null access Bus.Controller;
      Addr : Device_Address) is limited private;

   function Address_Of (D : Device) return Device_Address is (D.Addr);

   --  The three transfers of Controller_Signature, with the address
   --  already bound. Each starts with START and ends with STOP.
   procedure Write
     (D    : in out Device;
      Data : Byte_Array;
      Stat : out Status)
     with Pre => Data'Length in 1 .. Max_Transfer;

   procedure Read
     (D    : in out Device;
      Data : out Byte_Array;
      Stat : out Status)
     with Pre => Data'Length in 1 .. Max_Transfer;

   --  A register read: Command, repeated START, then Data, with no
   --  STOP between.
   procedure Write_Read
     (D       : in out Device;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status)
     with Pre => Command'Length in 1 .. Max_Transfer
                 and then Data'Length in 1 .. Max_Transfer;

private
   type Device
     (Port : not null access Bus.Controller;
      Addr : Device_Address) is limited record
      null;
   end record;
end Keel.Bus.I2C.Device;
