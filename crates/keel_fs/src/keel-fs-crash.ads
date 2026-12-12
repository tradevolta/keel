--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.Crash: a crash dump as 64 bytes of flash. Little-endian
--  words: the magic "KCD1", a sequence number, the nine words of a
--  Keel.Faults.Dump, zeros, and a CRC-32 of the 60 bytes before it.
--  A slot still erased reads as all 0xFF and is free.
with Interfaces; use Interfaces;
with Keel.Faults;

package Keel.FS.Crash
  with Pure, SPARK_Mode
is
   Slot_Size : constant := 64;
   subtype Slot is Byte_Array (0 .. Slot_Size - 1);

   --  "KCD1" read as a little-endian word
   Magic : constant Unsigned_32 := 16#3144_434B#;

   function Encode (D : Keel.Faults.Dump; Sequence : Unsigned_32)
     return Slot;

   --  Valid: the magic and the CRC are right; D and Sequence are
   --  only meaningful then
   procedure Decode
     (S : Slot; D : out Keel.Faults.Dump; Sequence : out Unsigned_32;
      Valid : out Boolean);

   function Is_Erased (S : Slot) return Boolean is
     (for all B of S => B = Keel.Flash.Erased);
end Keel.FS.Crash;
