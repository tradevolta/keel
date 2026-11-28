Configure
  (Audio_Block, Mic_SM, PDM.Code, Offset,
   (Clock => Rate,
    Side_Base => Clock,
    In_Base => Data,
    --  The first bit in ends up at the top of its word
    In_Shift => Shift_Left,
    Autopush => True,
    Push_Threshold => 32,
    FIFO => Join_RX,
    others => <>));
--  CLK an output, DAT an input
Set_Directions (Audio_Block, Mic_SM, Clock, 1, 1);
Set_Directions (Audio_Block, Mic_SM, Data, 1, 0);

--  The DMA goes round the ring, a half a round, for ever
Mic_Buffers.Lend (Mic_Ring, Ring);
DMA.Start
  (Mic_Channel,
   (From => Register (RX_FIFO (Audio_Block, Mic_SM)),
    To => Ring,
    Size => Keel.DMA.Word,
    Count => PDM_Half'Length,
    Paced_By => DMA.Request (RX_DREQ (Audio_Block, Mic_SM)),
    Mode => DMA.Repeat,
    Wrap => Mic_Wrap,
    others => <>),
   Stat);
if Stat /= Ok then
   return;
end if;
