procedure Command (Index : Byte; Arg : Unsigned_32; R1 : out Byte)
is
   F : SPI_Bytes (0 .. 5);
   B : Byte;
begin
   Clock_In (B);
   F (0) := 16#40# or Index;
   for I in 1 .. 4 loop
      F (I) := Byte (Shift_Right (Arg, 32 - 8 * I) and 16#FF#);
   end loop;
   F (5) := Shift_Left (CRC.CRC7 (Byte_Array (F (0 .. 4))), 1) or 1;
   Link.Write (Bus, F);
   R1 := 16#FF#;
   for I in 1 .. 8 loop
      Clock_In (R1);
      exit when (R1 and 16#80#) = 0;
   end loop;
end Command;
