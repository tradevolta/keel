function File_Name return String is
begin
   if Wall_Clock.Is_Set then
      declare
         T : constant Keel.RTC.Date_Time := Wall_Clock.Now;
      begin
         return Digits_Of (T.Year mod 100, 2)
           & Digits_Of (T.Month, 2) & Digits_Of (T.Day, 2)
           & Digits_Of (T.Hour, 2) & ".CSV";
      end;
   end if;
   return "B" & Digits_Of (Boots mod 10_000, 4)
     & Digits_Of (Board.Uptime_Ms / 3_600_000 mod 1_000, 3)
     & ".CSV";
end File_Name;
