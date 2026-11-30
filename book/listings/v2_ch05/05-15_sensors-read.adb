procedure Read (S : in out Sample) is
   Stat    : Reading_Status;
   Air_Ok  : Boolean := False;
   Humid_Ok : Boolean := False;
   T  : SHT.Centi_Celsius;
   RH : SHT.Centi_Percent;
   R  : Keel.Drivers.BME280.Reading;
begin
   if BME.Ready (Air) then
      BME.Start (Air, Port, Stat);
      Check_Bus (BME.Last_Bus_Status (Air));
   end if;
   SHT.Start (Humid, Port, Stat);
   Check_Bus (SHT.Last_Bus_Status (Humid));
   Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + Convert);
   if BME.Ready (Air) then
      BME.Collect (Air, Port, R, Stat);
      Check_Bus (BME.Last_Bus_Status (Air));
      if Stat = Ok then
         S.Centi_C := R.Centi_C;
         S.Centi_RH := R.Centi_RH;
         S.Pascals := R.Pascals;
         Air_Ok := True;
      end if;
   end if;
   SHT.Collect (Humid, Port, T, RH, Stat);
   Check_Bus (SHT.Last_Bus_Status (Humid));
   if Stat = Ok then
      S.SHT_C := T;
      S.SHT_RH := RH;
      Humid_Ok := True;
   end if;
   S.Good := Air_Ok and then Humid_Ok;
end Read;
