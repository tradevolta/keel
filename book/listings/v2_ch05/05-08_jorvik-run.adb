procedure Run is
   S            : Keel.Exec.Schedule.State;
   Began, Ended : Keel.Time.Time;
begin
   Books.Wait_Open;
   S := Keel.Exec.Schedule.Start (Keel.Time.Jorvik.Clock, Phase);
   loop
      Keel.Time.Jorvik.Wait_Until (S.Next);
      Began := Keel.Time.Jorvik.Clock;
      Job;
      Ended := Keel.Time.Jorvik.Clock;
      Keel.Exec.Schedule.Advance (S, Ended, Period);
      Books.Record_Run (S, Ended - Began);
   end loop;
end Run;
