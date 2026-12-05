procedure Record_Run
  (S : Keel.Exec.Schedule.State;
   Run : Keel.Time.Time_Span;
   Late : Keel.Time.Time_Span := 0) is
begin
   Stats.Releases := S.Releases;
   Stats.Overruns := S.Overruns;
   Stats.Last_Run := Run;
   if Run > Stats.Longest_Run then
      Stats.Longest_Run := Run;
   end if;
   Stats.Last_Late := Late;
   if Late < Stats.Least_Late then
      Stats.Least_Late := Late;
   end if;
   if Late > Stats.Most_Late then
      Stats.Most_Late := Late;
   end if;
end Record_Run;
