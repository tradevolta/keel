--  SPDX-License-Identifier: Apache-2.0
--  Keel.Flash: a region of a chip's own flash that a program keeps
--  data in: the signature the stores above it are written against,
--  which Keel.Flash.RP2350 and Keel.Flash.STM32G4 provide. Erase sets
--  a sector to 0xFF; Program only clears bits, eight bytes at a time.
with Interfaces;

package Keel.Flash
  with Pure, SPARK_Mode
is
   subtype Byte is Interfaces.Unsigned_8;
   type Byte_Array is array (Natural range <>) of Byte;

   --  What erased flash reads as
   Erased : constant Byte := 16#FF#;

   --  The smallest piece Program writes, on both chips: the STM32G4
   --  programs 64-bit double words, each once, because of its ECC
   --  (RM0440 Rev 9, 3.3.7). The RP2350 programs 256-byte pages, and
   --  its backend fills the rest of a page with 0xFF, which leaves
   --  the bytes already there as they are.
   Program_Unit : constant := 8;

   function Aligned (N : Natural) return Boolean is
     (N mod Program_Unit = 0);

   --  A region: Sectors sectors of Sector_Size bytes, addressed from
   --  0 at its start. Read copies bytes out; Program writes Data at
   --  Offset, both multiples of Program_Unit, into erased flash only;
   --  Erase sets sector S to Erased.
   generic
      Sector_Size : Positive;
      Sectors : Positive;
      with procedure Read (Offset : Natural; Data : out Byte_Array);
      with procedure Program
        (Offset : Natural; Data : Byte_Array; Stat : out Status);
      with procedure Erase (S : Natural; Stat : out Status);
   package Region_Signature is
      pragma Warnings (Off, Read);
      pragma Warnings (Off, Program);
      pragma Warnings (Off, Erase);
   end Region_Signature;
end Keel.Flash;
