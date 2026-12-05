procedure Run is
   S : Keel.Exec.Schedule.State;
   Release : Keel.Time.Time;
   Began, Ended : Keel.Time.Time;
begin
   Books.Wait_Open;
   S := Keel.Exec.Schedule.Start (Keel.Time.Jorvik.Clock, Phase);
   loop
      Release := S.Next;
      Keel.Time.Jorvik.Wait_Until (Release);
      Began := Keel.Time.Jorvik.Clock;
      Job;
      Ended := Keel.Time.Jorvik.Clock;
      Keel.Exec.Schedule.Advance (S, Ended, Period);
      Books.Record_Run (S, Ended - Began, Began - Release);
   end loop;
end Run;
