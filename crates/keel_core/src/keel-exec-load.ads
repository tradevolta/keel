--  SPDX-License-Identifier: Apache-2.0
--  Keel.Exec.Load: how busy a task is. The runtime keeps each
--  task's execution time, a total that only grows. A Meter takes
--  that total and the clock at each look and works out the share of
--  the time since the last look, in tenths of a percent.
with Keel.Time;

package Keel.Exec.Load
  with Pure, SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   subtype Per_Mille is Natural range 0 .. 1_000;

   --  Spans up to 2**50 microseconds, about 36 years
   subtype Span is Keel.Time.Time_Span range 0 .. 2**50;

   --  Busy of Elapsed, in tenths of a percent, rounded down and
   --  never over 1 000: a total read a moment after the clock can
   --  be slightly ahead of it
   function Share (Busy : Span; Elapsed : Span) return Per_Mille
     with Pre  => Elapsed > 0,
          Post => (if Busy >= Elapsed then Share'Result = 1_000
                   else Long_Long_Integer (Share'Result)
                        * Long_Long_Integer (Elapsed)
                        <= Long_Long_Integer (Busy) * 1_000);

   type Meter is record
      Last_Busy : Span := 0;
      Last_At   : Keel.Time.Time := 0;
      --  The share over the last interval, and the largest so far
      Current   : Per_Mille := 0;
      Peak      : Per_Mille := 0;
   end record
     with Predicate => Meter.Peak >= Meter.Current;

   --  Look again: Busy_Total is the task's execution time so far and
   --  Now the clock. A look less than a microsecond after the last
   --  changes nothing but is not an error.
   procedure Look
     (M          : in out Meter;
      Busy_Total : Span;
      Now        : Keel.Time.Time)
     with Pre  => Busy_Total >= M.Last_Busy
                  and then Now >= M.Last_At
                  and then Now <= Keel.Time.Max_Clock
                  and then Keel.Time.Time_Span (Now - M.Last_At)
                           in Span,
          Post => M.Last_Busy = Busy_Total
                  and then M.Last_At = Now
                  and then M.Peak >= M.Current
                  and then M.Peak >= M.Peak'Old
                  and then (if Now = M.Last_At'Old
                            then M.Current = M.Current'Old);
end Keel.Exec.Load;
