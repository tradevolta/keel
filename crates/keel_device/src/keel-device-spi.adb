--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Spi
  with SPARK_Mode => Off
is
   procedure Write_Byte
     (D : in out Spi_Device'Class; Value : Byte;
      Stat : out Keel.Device.Status) is
   begin
      D.Write ([Value], Stat);
   end Write_Byte;

   procedure Read_Byte
     (D : in out Spi_Device'Class; Value : out Byte;
      Stat : out Keel.Device.Status)
   is
      B : Byte_Array (0 .. 0);
   begin
      D.Read (B, Stat);
      Value := B (0);
   end Read_Byte;

   function Get_Connection_Settings
     (D : Spi_Device'Class) return Connection_Settings
   is (D.Settings);

   function Is_Open (D : Spi_Device'Class) return Boolean is
     (D.Opened);
end Keel.Device.Spi;
