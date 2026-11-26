procedure Sample (Raw : Levels) is
   Changed : Boolean;
   Queued  : Boolean;
begin
   if not Started then
      --  Released, the pull-up holds a button's pin high
      for D of Buttons loop
         Reset (D, High);
      end loop;
      Started := True;
   end if;
   for B in Button loop
      Sample (Buttons (B), Raw (B), Changed);
      if Changed and then Stable (Buttons (B)) = Low then
         Count (B) := Count (B) + 1;
         Fire (B, Queued);
         if not Queued then
            Lost (B) := Lost (B) + 1;
         end if;
      end if;
   end loop;
end Sample;
