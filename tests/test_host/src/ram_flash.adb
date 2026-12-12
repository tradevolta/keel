--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
package body Ram_Flash is
   procedure Read (Offset : Natural; Data : out Byte_Array) is
   begin
      Data := Mem (Offset .. Offset + Data'Length - 1);
   end Read;

   procedure Program
     (Offset : Natural; Data : Byte_Array; Stat : out Status) is
   begin
      if Refuse then
         Refuse := False;
         Stat := Timeout;
         return;
      end if;
      for I in Data'Range loop
         declare
            M : Byte renames Mem (Offset + I - Data'First);
         begin
            M := M and Data (I);
         end;
      end loop;
      Stat := Ok;
   end Program;

   procedure Erase (S : Natural; Stat : out Status) is
   begin
      Mem (S * Sector_Size .. (S + 1) * Sector_Size - 1) :=
        [others => Erased];
      Stat := Ok;
   end Erase;
end Ram_Flash;
