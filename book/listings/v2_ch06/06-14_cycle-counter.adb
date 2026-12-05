procedure Start_Cycle_Counter is
begin
   DEMCR := (DEMCR with delta TRCENA => True);
   DWT_Ctrl := (DWT_Ctrl with delta CYCCNTENA => True);
end Start_Cycle_Counter;

function Cycles return Interfaces.Unsigned_32 is (DWT_CYCCNT);
