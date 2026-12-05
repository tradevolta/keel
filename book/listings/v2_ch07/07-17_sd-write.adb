--  CMD24, a gap byte and the start token, the block and its
--  CRC-16; then the data response and the busy wait, up to 500 ms
procedure Write_Once
  (C : in out Card; N : Block_Number; Data : Block)
is
   Sum : constant Unsigned_16 := CRC.CRC16 (Data);
   Head : constant SPI_Bytes (0 .. 1) := [16#FF#, Start_Token];
   Tail : constant SPI_Bytes (0 .. 1) :=
     [Byte (Shift_Right (Sum, 8)), Byte (Sum and 16#FF#)];
   Deadline : Keel.Time.Time;
   R1, Reply, B : Byte;
   Good : Boolean;
begin
   Take (C, Good);
   if not Good then
      return;
   end if;
   Command (24, Address (C, N), R1);
   if R1 /= 0 then
      C.Response := R1;
      C.Last := (if R1 = 16#FF# then Timeout else Refused);
      Done;
      return;
   end if;
   Link.Write (Bus, Head);
   Link.Write (Bus, SPI_Bytes (Data));
   Link.Write (Bus, Tail);
   Clock_In (Reply);
   if (Reply and 16#1F#) /= 16#05# then
      C.Response := Reply;
      C.Last := (if (Reply and 16#1F#) = 16#0B# then Bad_CRC
                 else Refused);
   else
      --  The card holds its data line low while it programs
      Deadline := After (500);
      loop
         Clock_In (B);
         exit when B /= 0 or else Timer.Clock >= Deadline;
      end loop;
      C.Last := (if B = 0 then Timeout else None);
   end if;
   Done;
end Write_Once;
