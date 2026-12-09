--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.I2C.Device_Registers
  with SPARK_Mode
is
   procedure Read
     (D    : in out Dev.Device;
      Reg  : Byte;
      Data : out Byte_Array;
      Stat : out Status)
   is
      Command : Byte_Array (1 .. 1) := [1 => Reg];
   begin
      Dev.Write_Read (D, Command, Data, Stat);
   end Read;

   procedure Read_8
     (D     : in out Dev.Device;
      Reg   : Byte;
      Value : out Byte;
      Stat  : out Status)
   is
      Data : Byte_Array (1 .. 1);
   begin
      Read (D, Reg, Data, Stat);
      Value := Data (1);
   end Read_8;

   procedure Write
     (D    : in out Dev.Device;
      Reg  : Byte;
      Data : Byte_Array;
      Stat : out Status)
   is
      Buffer : Byte_Array (1 .. Data'Length + 1);
   begin
      Buffer (1) := Reg;
      Buffer (2 .. Buffer'Last) := Data;
      Dev.Write (D, Buffer, Stat);
   end Write;

   procedure Write_8
     (D     : in out Dev.Device;
      Reg   : Byte;
      Value : Byte;
      Stat  : out Status)
   is
      Data : constant Byte_Array (1 .. 1) := [1 => Value];
   begin
      Write (D, Reg, Data, Stat);
   end Write_8;
end Keel.Bus.I2C.Device_Registers;
