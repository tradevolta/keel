--  Hand a buffer to the controller: the length, PID and FULL
--  first, then AVAILABLE once clk_usb has seen them (12.7.3.7.1).
--  RP2350's double-read fix makes the order a habit more than a
--  need, but it costs four cycles.
procedure Hand_Over (E : Endpoint; Length : Packet_Length) is
   Word : Unsigned_32 := Unsigned_32 (Length);
begin
   if Next_PID_1 (E.Number, E.Dir) then
      Word := Word or PID_1;
   end if;
   if E.Dir = Data_In then
      Word := Word or Full or Last_Buffer;
   end if;
   Next_PID_1 (E.Number, E.Dir) := not Next_PID_1 (E.Number, E.Dir);
   Words (Buffer_Word (E)) := Word;
   for I in 1 .. 4 loop
      Keel.Cortex_M.NOP;
   end loop;
   Words (Buffer_Word (E)) := Word or Available;
end Hand_Over;
