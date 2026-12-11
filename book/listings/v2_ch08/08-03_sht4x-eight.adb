function Eight_Steps (C : Byte) return Byte is
   R : Byte := C;
begin
   for I in 1 .. 8 loop
      pragma Loop_Invariant (Bits (R, 9 - I) = Bits (C, 8));
      R := Step (R);
   end loop;
   return R;
end Eight_Steps;
