--  SPDX-License-Identifier: Apache-2.0
--  A flash region in RAM: Erase sets a sector to 0xFF, Program only
--  clears bits, and Refuse makes the next operation fail
with Keel;       use Keel;
with Keel.Flash; use Keel.Flash;

package Ram_Flash is
   Sector_Size : constant := 256;
   Sectors : constant := 2;
   Mem : Byte_Array (0 .. Sector_Size * Sectors - 1) :=
     [others => Erased];
   Refuse : Boolean := False;

   procedure Read (Offset : Natural; Data : out Byte_Array);
   procedure Program
     (Offset : Natural; Data : Byte_Array; Stat : out Status);
   procedure Erase (S : Natural; Stat : out Status);

   package Region is new Keel.Flash.Region_Signature
     (Sector_Size, Sectors, Read, Program, Erase);
end Ram_Flash;
