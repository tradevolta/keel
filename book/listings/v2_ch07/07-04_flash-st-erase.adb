--  Page erase in bank 2 (3.3.6)
procedure Erase (S : Natural; Stat : out Status) is
begin
   if not Usable or else S >= Count then
      Stat := Not_Supported;
      return;
   end if;
   Begin_Operation;
   CR := (PER => True, PNB => Page_Number (First + S),
          BKER => True, others => <>);
   CR := (PER => True, PNB => Page_Number (First + S),
          BKER => True, STRT => True, others => <>);
   Wait_Idle;
   Stat := (if Errors then Not_Supported else Ok);
   End_Operation;
end Erase;
