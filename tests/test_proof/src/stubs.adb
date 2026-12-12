--  SPDX-License-Identifier: Apache-2.0
package body Stubs
  with SPARK_Mode => Off
is
   procedure Put_Line (Line : String) is null;

   procedure Read (Offset : Natural; Data : out Byte_Array) is
   begin
      Data := [others => Erased];
   end Read;

   procedure Program
     (Offset : Natural; Data : Byte_Array; Stat : out Status) is
   begin
      Stat := Ok;
   end Program;

   procedure Erase (S : Natural; Stat : out Status) is
   begin
      Stat := Ok;
   end Erase;
end Stubs;
