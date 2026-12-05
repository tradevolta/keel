--  SPDX-License-Identifier: Apache-2.0
--  A flash region that reads as erased and accepts every write, so
--  that Keel.FS.KV can be instantiated and proved
with Keel.Flash; use Keel.Flash;

package Stub_Flash
  with SPARK_Mode
is
   procedure Read (Offset : Natural; Data : out Byte_Array);
   procedure Program
     (Offset : Natural; Data : Byte_Array; Stat : out Keel.Status);
   procedure Erase (S : Natural; Stat : out Keel.Status);

   package Sig is new Region_Signature
     (Sector_Size => 4096, Sectors => 2,
      Read => Read, Program => Program, Erase => Erase);
end Stub_Flash;
