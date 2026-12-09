--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.I2C.Device
  with SPARK_Mode
is
   procedure Write
     (D    : in out Device;
      Data : Byte_Array;
      Stat : out Status) is
   begin
      Bus.Write (D.Port.all, D.Addr, Data, Stat);
   end Write;

   procedure Read
     (D    : in out Device;
      Data : out Byte_Array;
      Stat : out Status) is
   begin
      Bus.Read (D.Port.all, D.Addr, Data, Stat);
   end Read;

   procedure Write_Read
     (D       : in out Device;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status) is
   begin
      Bus.Write_Read (D.Port.all, D.Addr, Command, Data, Stat);
   end Write_Read;
end Keel.Bus.I2C.Device;
