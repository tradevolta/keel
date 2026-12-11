--  Sensirion's CRC-8 (datasheet 4.4): polynomial 0x31, start at
--  0xFF, over the two bytes
function CRC (Hi, Lo : Byte) return Byte is
   R : Interfaces.Unsigned_8 := 16#FF#;
   procedure Feed (B : Byte) is
   begin
      R := R xor B;
      for Bit in 1 .. 8 loop
         if (R and 16#80#) /= 0 then
            R := Interfaces.Shift_Left (R, 1) xor 16#31#;
         else
            R := Interfaces.Shift_Left (R, 1);
         end if;
      end loop;
   end Feed;
begin
   Feed (Hi);
   Feed (Lo);
   return R;
end CRC;
