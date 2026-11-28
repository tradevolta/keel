--  A level for the last 125 ms
procedure New_Window (Mean : Power) is
begin
   Counted := Counted + 1;
   Last_dBFS := dBFS (Mean);
   if Counted <= Settle_Windows then
      Shown.State := Settling;
      return;
   end if;
   Record_Level (Shown, Last_dBFS + Full_Scale_SPL + Cal);
   if Chiming then
      Shown.State := Chiming;
      Deaf := Hold_Windows;
   elsif Deaf > 0 then
      Deaf := Deaf - 1;
   elsif Last_dBFS < No_Signal then
      Shown.State := Quiet;
   else
      Shown.State := Listening;
      Shown.Max := Integer'Max (Shown.Max, Shown.Level);
      if Shown.Level >= Shown.Threshold then
         Chime;
         Shown.State := Chiming;
      end if;
   end if;
end New_Window;
