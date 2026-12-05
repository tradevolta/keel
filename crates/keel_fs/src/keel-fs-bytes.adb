--  SPDX-License-Identifier: Apache-2.0
package body Keel.FS.Bytes
  with SPARK_Mode
is
   procedure Put_16
     (A : in out Byte_Array; I : Natural; V : Unsigned_16)
   is
   begin
      A (I) := Byte (V and 16#FF#);
      A (I + 1) := Byte (Shift_Right (V, 8));
   end Put_16;

   procedure Put_32
     (A : in out Byte_Array; I : Natural; V : Unsigned_32)
   is
   begin
      A (I) := Byte (V and 16#FF#);
      A (I + 1) := Byte (Shift_Right (V, 8) and 16#FF#);
      A (I + 2) := Byte (Shift_Right (V, 16) and 16#FF#);
      A (I + 3) := Byte (Shift_Right (V, 24));
   end Put_32;
end Keel.FS.Bytes;
