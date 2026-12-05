--  Copy the newest value of every key into the next sector, then
--  write its header: until that last write, Mount still finds the
--  old sector, whole
procedure Compact (S : in out Store; Stat : out Result)
  with Pre => Geometry_OK and then Is_Mounted (S),
       Post => Is_Mounted (S)
is
   Target : constant Natural := (S.Active + 1) mod Flash.Sectors;
   P : Natural := Header_Size;
   Q : Natural := Header_Size;
   H : Unit;
   R : Record_Buffer;
   Good : Boolean;
   St : Status;
begin
   Flash.Erase (Target, St);
   if St /= Ok then
      Stat := Device_Error;
      return;
   end if;
   while P < S.End_Pos and then P <= Flash.Sector_Size - 8 loop
      pragma Loop_Invariant
        (Q in Header_Size .. P and then Keel.Flash.Aligned (Q)
         and then Is_Mounted (S));
      pragma Loop_Variant (Increases => P);
      Flash.Read (Base (S.Active) + P, H);
      exit when not Sane (H)
        or else Size_Of (H) > Flash.Sector_Size - P;
      Read_Record (S.Active, P, H, R, Good);
      if Good and then R (2) = Has_Value
        and then Newest (S, Key_Of (R), P) = P
      then
         Flash.Program (Base (Target) + Q, R (0 .. Size_Of (H) - 1),
                        St);
         if St /= Ok then
            Stat := Device_Error;
            return;
         end if;
         Q := Q + Size_Of (H);
      end if;
      P := P + Size_Of (H);
   end loop;
   Write_Header (Target, S.Generation + 1, Stat);
   if Stat = Ok then
      S.Active := Target;
      S.Generation := S.Generation + 1;
      S.End_Pos := Q;
      S.Write_Pos := Q;
   end if;
end Compact;
