--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 5 on the host. The Jorvik backend runs on the
--  native runtime with the Jorvik profile: events, the clock, jobs
--  that run every period, and a double buffer between two tasks.
--  The arithmetic under them (the schedule, the load, the stack
--  paint, the filters, the buffer's rules) is checked against
--  models written differently. A Chapter 1 sensor driver runs,
--  unchanged, in a periodic task.
with Ada.Text_IO;          use Ada.Text_IO;
with Interfaces;           use Interfaces;
with Keel;                 use Keel;
with Keel.Exec.Jorvik;
with Keel.Exec.Load;
with Keel.Exec.Schedule;
with Keel.Exec.Stack;
with Keel.Filter;
with Keel.Sync.Double_Buffer;
with Keel.Sync.Jorvik;
with Keel.Time;
with Keel.Time.Jorvik;
with Rig;

procedure Seam_Host is
   use type Keel.Status;
   subtype Time is Keel.Time.Time;
   subtype Time_Span is Keel.Time.Time_Span;
   use type Time;
   use type Time_Span;
   function Milliseconds (N : Natural) return Time_Span
     renames Keel.Time.Milliseconds;
   package Sync renames Keel.Sync.Jorvik;
   package Sched renames Keel.Exec.Schedule;

   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Image (N : Long_Long_Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Image;

   function Ms (T : Time_Span) return String is
     (Image (Long_Long_Integer (T) / 1_000) & "."
      & Image (Long_Long_Integer (T) mod 1_000 / 100) & " ms");

   --  A small deterministic generator, so a failure repeats
   Seed : Unsigned_64 := 16#2545_F491_4F6C_DD1D#;
   function Random (N : Positive) return Natural is
   begin
      Seed := Seed xor Shift_Left (Seed, 13);
      Seed := Seed xor Shift_Right (Seed, 7);
      Seed := Seed xor Shift_Left (Seed, 17);
      return Natural (Seed mod Unsigned_64 (N));
   end Random;

   function Elapsed (Since : Time) return Time_Span is
     (Keel.Time.Jorvik.Clock - Since);

   procedure Sleep (Millis : Natural) is
   begin
      Keel.Time.Jorvik.Wait_Until
        (Keel.Time.Jorvik.Clock + Milliseconds (Millis));
   end Sleep;

   ------------
   -- Events --
   ------------

   procedure Test_Events is
      Stat   : Status;
      Began  : Time;
      Took   : Time_Span;
   begin
      Put_Line ("Keel.Sync.Jorvik: events");
      Sync.Signal (Rig.Plain);
      Check ("a signal before the wait is kept", Sync.Is_Set (Rig.Plain));
      Began := Keel.Time.Jorvik.Clock;
      Sync.Wait (Rig.Plain);
      Check ("...and Wait returns at once, clearing it",
             Elapsed (Began) < 10_000 and then not Sync.Is_Set (Rig.Plain));

      Rig.Signal_After (1, 30);
      Began := Keel.Time.Jorvik.Clock;
      Sync.Wait (Rig.Plain);
      Took := Elapsed (Began);
      Put_Line ("  woken by another task after " & Ms (Took));
      Check ("a wait lasts until the other task signals",
             Took >= 29_000 and then Took < 300_000);

      Began := Keel.Time.Jorvik.Clock;
      Sync.Wait (Rig.Timed, Began + Milliseconds (40), Stat);
      Took := Elapsed (Began);
      Put_Line ("  deadline in 40 ms: " & Stat'Image & " after "
                & Ms (Took));
      Check ("no event: Timeout, no sooner than the deadline",
             Stat = Timeout and then Took >= 39_900
             and then Took < 300_000);
      Check ("...and the event is as it was", not Sync.Is_Set (Rig.Timed));

      Rig.Signal_After (2, 20);
      Began := Keel.Time.Jorvik.Clock;
      Sync.Wait (Rig.Timed, Began + Milliseconds (800), Stat);
      Took := Elapsed (Began);
      Put_Line ("  event at 20 ms, deadline 800 ms: " & Stat'Image
                & " after " & Ms (Took));
      Check ("an event before the deadline: Ok at once",
             Stat = Ok and then Took < 300_000);
      Began := Keel.Time.Jorvik.Clock;
      Sync.Wait (Rig.Timed, Began + Milliseconds (60), Stat);
      Took := Elapsed (Began);
      Put_Line ("  next wait, 60 ms deadline: " & Stat'Image & " after "
                & Ms (Took));
      Check ("the next wait isn't cut short by the old timer",
             Stat = Timeout and then Took >= 59_900);

      Began := Keel.Time.Jorvik.Clock;
      Sync.Wait (Rig.Timed, Began + Time_Span'(-1), Stat);
      Check ("a deadline already passed: Timeout at once",
             Stat = Timeout and then Elapsed (Began) < 10_000);
      Sync.Signal (Rig.Timed);
      Sync.Wait (Rig.Timed, Keel.Time.Jorvik.Clock + Time_Span'(-1), Stat);
      Check ("...unless the event is set: Ok", Stat = Ok);
   end Test_Events;

   -----------
   -- Clock --
   -----------

   procedure Test_Clock is
      Last  : Time := Keel.Time.Jorvik.Clock;
      Now   : Time;
      Mono  : Boolean := True;
      Began : constant Time := Keel.Time.Jorvik.Clock;
      Took  : Time_Span;
   begin
      Put_Line ("Keel.Time.Jorvik: the clock");
      for I in 1 .. 100_000 loop
         Now := Keel.Time.Jorvik.Clock;
         Mono := Mono and then Now >= Last;
         Last := Now;
      end loop;
      Check ("100 000 reads never go backwards", Mono);
      Keel.Time.Jorvik.Wait_Until (Began + Milliseconds (25));
      Took := Elapsed (Began);
      Put_Line ("  Wait_Until 25 ms from the start took " & Ms (Took));
      Check ("Wait_Until returns at or after the deadline, soon after",
             Took >= 25_000 and then Took < 200_000);
   end Test_Clock;

   ---------------
   -- Periodic  --
   ---------------

   procedure Test_Jobs is
      Fast, Slow : Keel.Exec.Jorvik.Statistics;
   begin
      Put_Line ("Keel.Exec.Jorvik: periodic jobs, 20 ms, for 2 s");
      Rig.Start_Jobs;
      Sleep (2_000);
      Fast := Rig.Fast_Stats;
      Slow := Rig.Slow_Stats;
      Put_Line ("  fast job: " & Image (Fast.Releases) & " releases, "
                & Image (Fast.Overruns) & " overruns, longest "
                & Ms (Fast.Longest_Run) & ", off grid "
                & Ms (Rig.Fast_Jitter));
      Put_Line ("  slow job (50 ms a run): " & Image (Slow.Releases)
                & " releases, " & Image (Slow.Overruns)
                & " overruns, longest " & Ms (Slow.Longest_Run));
      Check ("the fast job ran about 100 times in 2 s",
             Fast.Releases in 95 .. 101);
      Check ("...and never overran", Fast.Overruns = 0);
      Check ("...on its grid, to within 10 ms",
             Rig.Fast_Jitter < 10_000);
      Check ("the slow job skips two releases of every three",
             Slow.Overruns = 2 * (Slow.Releases)
             or else Slow.Overruns in 2 * Slow.Releases - 2
                                   .. 2 * Slow.Releases + 2);
      Check ("...and keeps its grid, to within 10 ms",
             Rig.Slow_Jitter < 10_000);
      Check ("...in about 33 runs of 60 ms", Slow.Releases in 30 .. 36);
   end Test_Jobs;

   ------------------
   -- Double buffer --
   ------------------

   procedure Test_Buffer is
      R : Rig.Buffer_Report;
   begin
      Put_Line ("Keel.Sync.Jorvik.Double_Buffer: 2 ms writer, "
                & "5 ms reader, for 2 s");
      Rig.Start_Buffer;
      Sleep (2_000);
      R := Rig.Buffer_Result;
      Put_Line ("  published " & Image (Long_Long_Integer (R.Swapped))
                & ", refused " & Image (Long_Long_Integer (R.Refused))
                & ", read " & Image (Long_Long_Integer (R.Seen))
                & ", torn " & Image (Long_Long_Integer (R.Torn))
                & ", out of order "
                & Image (Long_Long_Integer (R.Out_Of_Order)));
      Check ("the reader got samples", R.Seen > 100);
      Check ("none was torn, though the writer fills a field at a time",
             R.Torn = 0);
      Check ("every sample seen is newer than the one before",
             R.Out_Of_Order = 0);
      Check ("some publishes were refused while the reader held the front",
             R.Refused > 0);
      Check ("written = taken + lost + waiting",
             Rig.Buffer_Rules_Hold);
   end Test_Buffer;

   ------------
   -- Driver --
   ------------

   procedure Test_Driver is
      S      : Rig.Sensor_Report;
      C, P   : Integer;
   begin
      Put_Line ("A Chapter 1 driver in a periodic task");
      Rig.Start_Sensor;
      Sleep (1_050);
      S := Rig.Sensor_Result;
      Rig.Read_Directly (C, P);
      Put_Line ("  task: " & Image (Long_Long_Integer (S.Reads))
                & " reads, " & Image (Long_Long_Integer (S.Good))
                & " good; last " & Image (Long_Long_Integer (S.Centi_C))
                & " cC, " & Image (Long_Long_Integer (S.Pascals))
                & " Pa");
      Put_Line ("  called directly: " & Image (Long_Long_Integer (C))
                & " cC, " & Image (Long_Long_Integer (P)) & " Pa");
      Check ("about ten reads in a second", S.Reads in 9 .. 11);
      Check ("all good", S.Good = S.Reads);
      Check ("the task and a direct call read the same",
             S.Centi_C = C and then S.Pascals = P);
   end Test_Driver;

   --------------
   -- Schedule --
   --------------

   procedure Test_Schedule is
      Cases   : constant := 200_000;
      Wrong   : Natural := 0;
      Phase_Wrong : Natural := 0;
      Late_Cases : Natural := 0;
   begin
      Put_Line ("Keel.Exec.Schedule against a loop");
      for I in 1 .. Cases loop
         declare
            Period : constant Sched.Period_Span :=
              Time_Span (1 + Random (5_000));
            Next0  : constant Time := Time (Random (1_000_000));
            Late   : constant Natural := Random (200_000);
            Now    : constant Time := Next0 + Time_Span (Late);
            S      : Sched.State := (Next => Next0, others => <>);
            Skipped : Long_Long_Integer := 0;
            Expect : Time := Next0 + Time_Span (Period);
         begin
            --  The model: step the grid until it passes Now
            while Expect <= Now loop
               Expect := Expect + Time_Span (Period);
               Skipped := Skipped + 1;
            end loop;
            Sched.Advance (S, Now, Period);
            if Skipped > 0 then
               Late_Cases := Late_Cases + 1;
            end if;
            if S.Next /= Expect or else S.Overruns /= Skipped
              or else S.Releases /= 1
            then
               Wrong := Wrong + 1;
            end if;
            if Time_Span (S.Next - Next0) mod Period /= 0 then
               Phase_Wrong := Phase_Wrong + 1;
            end if;
         end;
      end loop;
      Put_Line ("  " & Image (Cases) & " cases, "
                & Image (Long_Long_Integer (Late_Cases))
                & " with a skipped release");
      Check ("Next and Overruns are what stepping the grid gives",
             Wrong = 0);
      Check ("every Next is on the job's grid", Phase_Wrong = 0);
   end Test_Schedule;

   ----------
   -- Load --
   ----------

   procedure Test_Load is
      Wrong : Natural := 0;
      M     : Keel.Exec.Load.Meter;
      Busy  : Keel.Exec.Load.Span := 0;
      Now   : Time := 0;
      Biggest : Keel.Exec.Load.Per_Mille := 0;
   begin
      Put_Line ("Keel.Exec.Load against floating point");
      for I in 1 .. 100_000 loop
         declare
            Elapsed : constant Keel.Exec.Load.Span :=
              Time_Span (1 + Random (1_000_000));
            Busy_Part : constant Keel.Exec.Load.Span :=
              Time_Span (Random (Natural (Elapsed) + 1));
            Exact : constant Long_Float :=
              Long_Float (Busy_Part) * 1000.0 / Long_Float (Elapsed);
            Got : constant Keel.Exec.Load.Per_Mille :=
              Keel.Exec.Load.Share (Busy_Part, Elapsed);
         begin
            if Long_Float (Got) > Exact + 0.000_001
              or else Long_Float (Got) < Exact - 1.0
            then
               Wrong := Wrong + 1;
            end if;
         end;
      end loop;
      Check ("Share is the floor of busy / elapsed in tenths of a percent",
             Wrong = 0);
      --  A meter looked at every 100 ms by a task busy for 30 ms of
      --  each, then 5 ms of each, then flat out
      for Round in 1 .. 30 loop
         Now := Now + 100_000;
         Busy := Busy + (if Round <= 10 then 30_000
                         elsif Round <= 20 then 5_000 else 100_000);
         Keel.Exec.Load.Look (M, Busy, Now);
         Biggest := Keel.Exec.Load.Per_Mille'Max (Biggest, M.Current);
         if Round = 10 then
            Check ("30 ms in 100 ms reads 300", M.Current = 300);
         elsif Round = 20 then
            Check ("5 ms in 100 ms reads 50, the peak stays 300",
                   M.Current = 50 and then M.Peak = 300);
         end if;
      end loop;
      Check ("flat out reads 1000", M.Current = 1_000 and then M.Peak = 1_000);
      Keel.Exec.Load.Look (M, Busy, Now);
      Check ("a look with no time passed changes nothing",
             M.Current = 1_000);
   end Test_Load;

   -----------
   -- Stack --
   -----------

   procedure Test_Stack is
      use Keel.Exec.Stack;
      Wrong : Natural := 0;
   begin
      Put_Line ("Keel.Exec.Stack against a stack that grows down");
      for I in 1 .. 2_000 loop
         declare
            Size  : constant Positive := 1 + Random (400);
            S     : Words (1 .. Size) := [others => 0];
            Free  : constant Natural := Random (Size + 1);
            Used  : constant Natural := Random (Size - Free + 1);
         begin
            --  Paint the part the task has yet to reach, run the
            --  task (it writes Used words from the top, and a few
            --  that happen to equal the pattern), and look
            Paint (S, Free);
            Paint (S, Size - Free - Used + Free);
            for K in 1 .. Size loop
               if K > Size - Used then
                  S (K) := Unsigned_32 (K) * 3 + 1;
               elsif K > Free then
                  S (K) := 0;
               end if;
            end loop;
            Paint (S, Free);
            if Untouched (S) /= Free
              or else Used_Bytes (S) /= (Size - Free) * 4
            then
               Wrong := Wrong + 1;
            end if;
         end;
      end loop;
      Check ("Untouched counts the painted words below the first write",
             Wrong = 0);
      declare
         S : Words (1 .. 8) := [others => 0];
      begin
         Paint (S, 8);
         Check ("a fresh stack has used 0 bytes", Used_Bytes (S) = 0);
         S (8) := 16#DEAD_BEEF#;
         Check ("one word written at the top: 4 bytes", Used_Bytes (S) = 4);
         S (3) := 0;
         Check ("a write low down counts everything above it",
                Used_Bytes (S) = 24);
      end;
   end Test_Stack;

   -------------
   -- Filters --
   -------------

   procedure Test_Filter is
      use Keel.Filter;
      Wrong : Natural := 0;
      Plain : Integer := 0;
      F     : Smoother := Start (0);
      Stuck : Natural := 0;
      All_Reach : Boolean := True;
   begin
      Put_Line ("Keel.Filter");
      for A in -6 .. 6 loop
         for B in -6 .. 6 loop
            for C in -6 .. 6 loop
               declare
                  Lo : constant Integer := Integer'Min (A, Integer'Min (B, C));
                  Hi : constant Integer := Integer'Max (A, Integer'Max (B, C));
                  Mid : constant Integer := A + B + C - Lo - Hi;
               begin
                  if Median3 (A, B, C) /= Mid then
                     Wrong := Wrong + 1;
                  end if;
               end;
            end loop;
         end loop;
      end loop;
      Check ("Median3 is the middle of all 2 197 small triples", Wrong = 0);
      Check ("...and of one wild reading",
             Median3 (2_150, 2_151, 99_999) = 2_151);

      --  A step from 0 to 1 000, as an integer average and as Smoother
      for Step in 1 .. 200 loop
         Plain := Plain + (1_000 - Plain) / 4;
         Update (F, 1_000, 2);
      end loop;
      Stuck := 1_000 - Plain;
      Put_Line ("  200 steps toward 1000, shift 2: integer average "
                & Image (Long_Long_Integer (Plain)) & ", Smoother "
                & Image (Long_Long_Integer (Value (F))));
      Check ("an integer average stops 3 short (its dead band)",
             Stuck = 3);
      Check ("Smoother arrives", Value (F) = 1_000);
      for Shift in Shift_Count loop
         declare
            G : Smoother := Start (-500);
         begin
            for Step in 1 .. 20_000 loop
               Update (G, 700, Shift);
            end loop;
            Put_Line ("  shift" & Shift'Image & ": rests at "
                      & Image (Long_Long_Integer (Value (G))));
            if Shift <= 7 and then Value (G) /= 700 then
               All_Reach := False;
            end if;
         end;
      end loop;
      Check ("shifts 1 to 7 come to rest on the reading", All_Reach);
   end Test_Filter;

   -----------
   -- Rules --
   -----------

   procedure Test_Rules is
      use Keel.Sync.Double_Buffer;
      S        : State;
      Swapped, Got : Boolean;
      Held_Front   : Slot;
      Fine     : Boolean := True;
   begin
      Put_Line ("Keel.Sync.Double_Buffer: a random walk of the rules");
      for I in 1 .. 100_000 loop
         case Random (3) is
            when 0 =>
               declare
                  Before : constant State := S;
               begin
                  Publish (S, Swapped);
                  if S.Reading and then S.Front /= Before.Front then
                     Fine := False;
                  end if;
                  if Back (S) = S.Front then
                     Fine := False;
                  end if;
               end;
            when 1 =>
               if not S.Reading then
                  Acquire (S, Got);
                  Held_Front := S.Front;
               end if;
            when others =>
               if S.Reading then
                  if S.Front /= Held_Front then
                     Fine := False;
                  end if;
                  Release (S);
               end if;
         end case;
         if not Consistent (S) then
            Fine := False;
         end if;
      end loop;
      Put_Line ("  written" & S.Written'Image & ", taken" & S.Taken'Image
                & ", lost" & S.Lost'Image);
      Check ("Consistent held after every step, a reader's slot never "
             & "changed", Fine);
   end Test_Rules;
begin
   Put_Line ("Keel seam on the host, Jorvik profile, Keel " & Version);
   Test_Schedule;
   Test_Load;
   Test_Stack;
   Test_Filter;
   Test_Rules;
   Test_Clock;
   Test_Events;
   Test_Jobs;
   Test_Buffer;
   Test_Driver;
   New_Line;
   if Failures = 0 then
      Put_Line ("seam_host: all checks passed");
   else
      Put_Line ("seam_host:" & Failures'Image & " checks FAILED");
      raise Program_Error;
   end if;
end Seam_Host;
