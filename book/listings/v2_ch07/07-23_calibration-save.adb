procedure Save (O : Offsets; Stat : out Status) is
   Target : constant Copy :=
     (if not Valid (A) then A
      elsif not Valid (B) then B
      elsif Sequence (A) <= Sequence (B) then A
      else B);
   Next : constant Unsigned_32 :=
     Unsigned_32'Max ((if Valid (A) then Sequence (A) else 0),
                      (if Valid (B) then Sequence (B) else 0)) + 1;
begin
   EE.Write (Sensor_Bus.Port, Place (Target),
             Byte_Array (Encode (O, Next)), Stat);
   if Stat = Ok then
      --  Read both back: what Current gives is what the chip holds
      Load (Stat);
   end if;
end Save;
