--  Room, and erased: a cut write can leave bytes programmed
--  past the last record Mount could read
for Attempt in 1 .. 2 loop
   pragma Loop_Invariant (Is_Mounted (S));
   if S.Write_Pos <= Flash.Sector_Size - N then
      Flash.Read
        (Base (S.Active) + S.Write_Pos, Back (0 .. N - 1));
      exit when Blank (Back (0 .. N - 1));
   end if;
   if Attempt = 2 then
      Stat := Full;
      return;
   end if;
   Compact (S, Stat);
   if Stat /= Ok then
      return;
   end if;
end loop;
