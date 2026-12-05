--  Out of XIP, one ROM operation, back into XIP. Nothing here
--  may touch flash: no calls but through F, no checks, no tables.
procedure Run
  (F : ROM_Set;
   Erase : Boolean;
   Addr : Unsigned_32;
   Data : Address;
   Count : Unsigned_32)
  with Linker_Section => ".time_critical", No_Inline;
