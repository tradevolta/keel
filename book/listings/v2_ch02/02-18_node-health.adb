--  Read the counters; log a change of state, and restart from
--  bus-off where the controller doesn't by itself
procedure Watch_Health is
   Before : constant Error_State := Now.State;
begin
   Check (Port, Now);
   if Now.State /= Before then
      Shifts := Shifts + 1;
      Log.Warn ("can: " & State_Name (Now.State) & ", TEC "
                & Image (Now.TEC) & ", REC " & Image (Now.REC));
   end if;
   if Now.State = Bus_Off then
      Restart (Port);
   end if;
end Watch_Health;
