procedure Mount (S : in out Store; Stat : out Result) is
   Found : Boolean := False;
   Valid : Boolean;
   Gen : Unsigned_32;
   Sound : Boolean;
begin
   S.Mounted := False;
   for Sector in 0 .. Flash.Sectors - 1 loop
      Read_Generation (Sector, Valid, Gen);
      if Valid and then (not Found or else Gen > S.Generation) then
         Found := True;
         S.Active := Sector;
         S.Generation := Gen;
      end if;
   end loop;
   if not Found then
      Format (S, Stat);
      return;
   end if;
   Scan (S.Active, S.End_Pos, Sound, S.Torn);
   --  After a header that makes no sense, nothing more is written
   --  here: the next Put compacts first
   S.Write_Pos := (if Sound then S.End_Pos else Flash.Sector_Size);
   S.Mounted := True;
   Stat := Ok;
end Mount;
