--  SPDX-License-Identifier: Apache-2.0
package body Keel.FS.CRC
  with SPARK_Mode
is
   function CRC7 (Data : Byte_Array) return CRC_7 is
      C : Byte := 0;
   begin
      for B of Data loop
         pragma Loop_Invariant (C <= 127);
         for Bit in reverse 0 .. 7 loop
            pragma Loop_Invariant (C <= 127);
            declare
               In_Bit : constant Byte := Shift_Right (B, Bit) and 1;
               Top_Bit : constant Byte := Shift_Right (C, 6) and 1;
            begin
               C := Shift_Left (C, 1) and 16#7F#;
               if (In_Bit xor Top_Bit) = 1 then
                  C := C xor 16#09#;
               end if;
            end;
         end loop;
      end loop;
      return C;
   end CRC7;

   function CRC16 (Data : Byte_Array; From : Unsigned_16 := 0)
     return Unsigned_16
   is
      C : Unsigned_16 := From;
   begin
      for B of Data loop
         C := C xor Shift_Left (Unsigned_16 (B), 8);
         for Bit in 1 .. 8 loop
            if (C and 16#8000#) /= 0 then
               C := Shift_Left (C, 1) xor 16#1021#;
            else
               C := Shift_Left (C, 1);
            end if;
         end loop;
      end loop;
      return C;
   end CRC16;

   function Update (C : Unsigned_32; Data : Byte_Array)
     return Unsigned_32
   is
      R : Unsigned_32 := C;
   begin
      for B of Data loop
         R := R xor Unsigned_32 (B);
         for Bit in 1 .. 8 loop
            if (R and 1) /= 0 then
               R := Shift_Right (R, 1) xor 16#EDB8_8320#;
            else
               R := Shift_Right (R, 1);
            end if;
         end loop;
      end loop;
      return R;
   end Update;
end Keel.FS.CRC;
