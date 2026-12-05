--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.Bytes: the little-endian 16- and 32-bit fields that FAT
--  and the key/value store keep on the medium, read and written at
--  an index into a byte array. GNATprove shows that what Put writes,
--  Get reads back.
with Interfaces; use Interfaces;

package Keel.FS.Bytes
  with Pure, SPARK_Mode
is
   function Get_16 (A : Byte_Array; I : Natural) return Unsigned_16
   is (Unsigned_16 (A (I)) or Shift_Left (Unsigned_16 (A (I + 1)), 8))
     with Pre => A'Last >= 1 and then I in A'First .. A'Last - 1;

   function Get_32 (A : Byte_Array; I : Natural) return Unsigned_32
   is (Unsigned_32 (A (I))
       or Shift_Left (Unsigned_32 (A (I + 1)), 8)
       or Shift_Left (Unsigned_32 (A (I + 2)), 16)
       or Shift_Left (Unsigned_32 (A (I + 3)), 24))
     with Pre => A'Last >= 3 and then I in A'First .. A'Last - 3;

   procedure Put_16
     (A : in out Byte_Array; I : Natural; V : Unsigned_16)
     with Pre => A'Last >= 1 and then I in A'First .. A'Last - 1,
          Post => Get_16 (A, I) = V
                  and then (for all J in A'Range =>
                              (if J not in I .. I + 1
                               then A (J) = A'Old (J)));

   procedure Put_32
     (A : in out Byte_Array; I : Natural; V : Unsigned_32)
     with Pre => A'Last >= 3 and then I in A'First .. A'Last - 3,
          Post => Get_32 (A, I) = V
                  and then (for all J in A'Range =>
                              (if J not in I .. I + 3
                               then A (J) = A'Old (J)));
end Keel.FS.Bytes;
