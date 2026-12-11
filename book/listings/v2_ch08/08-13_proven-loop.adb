   loop
      Run.Step (State, Sensor_Bus.Port, Queue);
      if Rings.Length (Queue) >= Batch then
         Window.Drain (Queue, Sum);
         Log.Info ("window: " & Image (Sum.Count) & " readings from "
                   & Image (Sum.First) & " ms, T min "
                   & Fixed (Sum.Min, 2) & " mean "
                   & Fixed (Sum.Mean, 2) & " max "
                   & Fixed (Sum.Max, 2) & " C");
         Log.Info ("counts: pushed " & Count (Run.Pushed (State))
                   & ", dropped " & Count (Run.Dropped (State))
                   & ", rejected " & Count (Run.Rejected (State))
                   & ", restarts " & Count (Run.Restarts (State)));
      end if;
      Board.Idle;
   end loop;
end Proven_Sensor;
