--  SPDX-License-Identifier: Apache-2.0
--  Register access through a Keel.Bus.I2C.Device handle. The address
--  is already bound in the handle, so these calls name only the
--  register and the data, as a sensor driver does after construction.
with Keel.Bus.I2C;
with Keel.Bus.I2C.Device;

generic
   with package Dev is new Keel.Bus.I2C.Device (<>);
package Keel.Bus.I2C.Device_Registers
  with SPARK_Mode
is
   procedure Read
     (D    : in out Dev.Device;
      Reg  : Byte;
      Data : out Byte_Array;
      Stat : out Status)
     with Pre => Data'Length in 1 .. Max_Transfer;

   procedure Read_8
     (D     : in out Dev.Device;
      Reg   : Byte;
      Value : out Byte;
      Stat  : out Status);

   procedure Write
     (D    : in out Dev.Device;
      Reg  : Byte;
      Data : Byte_Array;
      Stat : out Status)
     with Pre => Data'Length in 1 .. Max_Transfer - 1;

   procedure Write_8
     (D     : in out Dev.Device;
      Reg   : Byte;
      Value : Byte;
      Stat  : out Status);
end Keel.Bus.I2C.Device_Registers;
