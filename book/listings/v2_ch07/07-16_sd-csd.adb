--  The card's size from its CSD register: version 1.0 (SDSC) or
--  2.0 (SDHC, SDXC), SD Physical Layer Specification 5.3
function Size_Of (CSD : SPI_Bytes) return Block_Number is
   function Bits (Hi, Lo : Natural) return Unsigned_32 is
      V : Unsigned_32 := 0;
   begin
      for B in reverse Lo .. Hi loop
         V := V * 2
           + Unsigned_32
               (Shift_Right
                  (CSD (CSD'First + (127 - B) / 8), B mod 8)
                and 1);
      end loop;
      return V;
   end Bits;
begin
   if Bits (127, 126) = 1 then
      return (Bits (69, 48) + 1) * 1024;
   else
      return (Bits (73, 62) + 1)
        * 2**Natural (Bits (49, 47) + 2)
        * 2**Natural (Bits (83, 80)) / 512;
   end if;
end Size_Of;
