--  SPDX-License-Identifier: Apache-2.0
--  A periodic job, for a task the program declares. The profile
--  wants a task's priority and core to be static, so the task is the
--  program's: it declares the task with its Priority, CPU and
--  Storage_Size, and the task's body is a call to Run. Instantiate
--  this at library level with the job and its period. Run waits for
--  Start, then runs Job once a Period, the first time Phase later.
with Keel.Exec.Schedule;
with Keel.Time;

generic
   Period : Keel.Exec.Schedule.Period_Span;
   Phase : Keel.Time.Time_Span := 0;
   with procedure Job;
package Keel.Exec.Jorvik.Periodic is
   --  The body of the task: never returns
   procedure Run;

   --  Release the task
   procedure Start;
   function Releases return Natural;
   function Overruns return Natural;
   function Statistics return Keel.Exec.Jorvik.Statistics;
   --  Start the longest run and the lateness over
   procedure Clear;
end Keel.Exec.Jorvik.Periodic;
