--  SPDX-License-Identifier: Apache-2.0
--  Keel.Exec.Schedule: when a periodic job runs next. A job is
--  released at Start plus a phase, then every Period. If one run
--  ends after the next release is due, the job missed it: Advance
--  skips every release that has passed, counts them, and keeps the
--  phase, so the job never runs twice in a row to catch up.
with Keel.Time;

package Keel.Exec.Schedule
  with Pure, SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   --  A period from 1 microsecond to about 12 days
   subtype Period_Span is Keel.Time.Time_Span range 1 .. 2**40;

   --  Counts stop at Count'Last, about 1.2e18, which no job reaches
   subtype Count is Long_Long_Integer range 0 .. 2**60;

   type State is record
      --  When the job is next due
      Next     : Keel.Time.Time := 0;
      --  Runs begun, and releases skipped
      Releases : Count := 0;
      Overruns : Count := 0;
   end record;

   --  The first release: Phase microseconds after Now
   function Start
     (Now : Keel.Time.Time; Phase : Keel.Time.Time_Span) return State
     with Pre  => Now <= Keel.Time.Max_Clock
                  and then Phase in 0 .. 2**40,
          Post => Start'Result.Next = Now + Phase
                  and then Start'Result.Releases = 0
                  and then Start'Result.Overruns = 0;

   --  The run released at S.Next is done, at time Now. The next
   --  release is the first one after Now on the period's grid:
   --  S.Next + Period if the run was in time, later if not.
   --  B microseconds after A, which may be negative
   function Between (A, B : Keel.Time.Time) return Long_Long_Integer is
     (Long_Long_Integer (B) - Long_Long_Integer (A));

   procedure Advance
     (S      : in out State;
      Now    : Keel.Time.Time;
      Period : Period_Span)
     with Pre  => Now <= Keel.Time.Max_Clock and then S.Next <= Now,
          Post => S.Next > Now
                  and then Between (Now, S.Next)
                           <= Long_Long_Integer (Period)
                  and then Between (S.Next'Old, S.Next)
                           mod Long_Long_Integer (Period) = 0
                  and then S.Releases = Count'Min (Count'Last,
                                                   S.Releases'Old + 1)
                  and then S.Overruns =
                    Count'Min
                      (Count'Last,
                       S.Overruns'Old
                       + Between (S.Next'Old, S.Next)
                         / Long_Long_Integer (Period) - 1);
end Keel.Exec.Schedule;
