--  SPDX-License-Identifier: Apache-2.0
--  Keel.Exec.Jorvik: the seam's periodic jobs on Ada tasks. Each
--  job is one task made by instantiating Periodic at library level,
--  as the profile requires: the task waits for Start, then runs the
--  job at its period with a delay until, so the period doesn't
--  drift. Keel.Exec.Schedule decides the next release and counts
--  the ones a slow run skipped. Priority orders the tasks on a core
--  (higher runs first); CPU pins the task to a core, 1 or 2 on the
--  RP2350, or leaves the runtime to choose.
with Keel.Exec.Schedule;
with Keel.Time;
with System;

package Keel.Exec.Jorvik
  with Preelaborate
is
   type Statistics is record
      Releases : Keel.Exec.Schedule.Count := 0;
      Overruns : Keel.Exec.Schedule.Count := 0;
      --  The last run and the longest, start to end of the job
      Last_Run : Keel.Time.Time_Span := 0;
      Longest_Run : Keel.Time.Time_Span := 0;
      --  How late the job began after its release: the last time,
      --  and the least and the most since the last Clear. Their
      --  difference is the release jitter.
      Last_Late : Keel.Time.Time_Span := 0;
      Least_Late : Keel.Time.Time_Span := Keel.Time.Time_Span'Last;
      Most_Late : Keel.Time.Time_Span := 0;
   end record;

   --  What a job's task and its owner share. The ceiling is high
   --  enough for any task of the program to call it.
   protected type Ledger
     (Ceiling : System.Any_Priority := System.Priority'Last)
     with Priority => Ceiling
   is
      procedure Open;
      entry Wait_Open;
      procedure Record_Run
        (S : Keel.Exec.Schedule.State;
         Run : Keel.Time.Time_Span;
         Late : Keel.Time.Time_Span := 0);
      --  Forget the longest run and the extremes of lateness
      procedure Clear;
      function Get return Statistics;
   private
      Opened : Boolean := False;
      Stats : Statistics;
   end Ledger;
end Keel.Exec.Jorvik;
