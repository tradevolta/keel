--  SPDX-License-Identifier: Apache-2.0
--  Volume 2, Chapter 8, exercise 5: a CRC-32 over one 32-bit word,
--  a bit at a time, 32 times round. Too many to unroll, so the loop
--  needs an invariant that says how far the definition has got.
with Interfaces; use Interfaces;

package CRC_Word
  with SPARK_Mode
is
   --  One step of the reflected CRC-32, polynomial 0xEDB88320
   function Step (C : Unsigned_32) return Unsigned_32 is
     (if (C and 1) = 1 then Shift_Right (C, 1) xor 16#EDB8_8320#
      else Shift_Right (C, 1));

   --  The definition: N steps
   function Steps (C : Unsigned_32; N : Natural) return Unsigned_32 is
     (if N = 0 then C else Steps (Step (C), N - 1))
     with Pre => N <= 32, Subprogram_Variant => (Decreases => N);

   function Thirty_Two_Steps (C : Unsigned_32) return Unsigned_32
     with Post => Thirty_Two_Steps'Result = Steps (C, 32);
end CRC_Word;
