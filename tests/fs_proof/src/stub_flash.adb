--  SPDX-License-Identifier: Apache-2.0
package body Stub_Flash
  with SPARK_Mode
is
   procedure Read (Offset : Natural; Data : out Byte_Array) is
      pragma Unreferenced (Offset);
   begin
      Data := [others => Erased];
   end Read;

   procedure Program
     (Offset : Natural; Data : Byte_Array; Stat : out Keel.Status)
   is
      pragma Unreferenced (Offset, Data);
   begin
      Stat := Keel.Ok;
   end Program;

   procedure Erase (S : Natural; Stat : out Keel.Status) is
      pragma Unreferenced (S);
   begin
      Stat := Keel.Ok;
   end Erase;
end Stub_Flash;
