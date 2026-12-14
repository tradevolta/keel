--  SPDX-License-Identifier: Apache-2.0
package body CRC_Word
  with SPARK_Mode
is
   function Thirty_Two_Steps (C : Unsigned_32) return Unsigned_32 is
      R : Unsigned_32 := C;
   begin
      for I in 1 .. 32 loop
         --  What is left to do, done, is the whole definition
         pragma Loop_Invariant (Steps (R, 33 - I) = Steps (C, 32));
         R := Step (R);
      end loop;
      return R;
   end Thirty_Two_Steps;
end CRC_Word;
