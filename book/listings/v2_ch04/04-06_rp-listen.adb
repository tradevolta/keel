procedure Listen (Bits : out PDM_Half; Whole : out Boolean) is
   First : Natural;
begin
   Catch_Up (Mic_Cursor, DMA.Rounds (Mic_Channel));
   First := Natural (Half_Of (Mic_Cursor.Next)) * PDM_Half'Length;
   for I in Bits'Range loop
      Bits (I) := Mic_Buffers.Peek (Mic_Ring, First + I);
   end loop;
   Finish (Mic_Cursor, DMA.Rounds (Mic_Channel), Whole);
end Listen;
