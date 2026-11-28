--  Two halfwords make a word, the first in at the top
procedure Listen (Bits : out PDM_Half; Whole : out Boolean) is
   First : Natural;
begin
   Catch_Up (Mic_Cursor, DMA.Rounds (Mic_Channel));
   First :=
     Natural (Half_Of (Mic_Cursor.Next)) * 2 * PDM_Half'Length;
   for I in Bits'Range loop
      Bits (I) :=
        Bits_32 (Mic_Buffers.Peek (Mic_Ring, First + 2 * I)) * 2**16
        + Bits_32 (Mic_Buffers.Peek (Mic_Ring, First + 2 * I + 1));
   end loop;
   Finish (Mic_Cursor, DMA.Rounds (Mic_Channel), Whole);
end Listen;
