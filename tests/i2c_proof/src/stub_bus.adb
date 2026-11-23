--  SPDX-License-Identifier: Apache-2.0
package body Stub_Bus
  with SPARK_Mode => Off
is
   procedure Write
     (Bus : in out Controller; To : Device_Address; Data : Byte_Array;
      Stat : out Status) is
   begin
      Bus.Calls := Bus.Calls + 1;
      Stat := Ok;
   end Write;

   procedure Read
     (Bus : in out Controller; From : Device_Address;
      Data : out Byte_Array; Stat : out Status) is
   begin
      Bus.Calls := Bus.Calls + 1;
      Data := [others => 0];
      Stat := Ok;
   end Read;

   procedure Write_Read
     (Bus : in out Controller; To : Device_Address;
      Command : Byte_Array; Data : out Byte_Array; Stat : out Status) is
   begin
      Bus.Calls := Bus.Calls + 1;
      Data := [others => 0];
      Stat := Ok;
   end Write_Read;
end Stub_Bus;
