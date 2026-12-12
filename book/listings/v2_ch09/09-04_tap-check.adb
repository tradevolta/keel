procedure Check (R : in out Run; Passed : Boolean; Name : String)
is
begin
   R.Done := R.Done + 1;
   if Passed then
      Put_Line ("ok " & Image (R.Done) & " - " & Name);
   else
      R.Failed := R.Failed + 1;
      Put_Line ("not ok " & Image (R.Done) & " - " & Name);
   end if;
end Check;
