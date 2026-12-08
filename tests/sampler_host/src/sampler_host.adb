--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 8 on the host: the sampler and the window against
--  a model of the SHT40, on a clock the test moves one millisecond
--  at a time. Each scenario prints what happened; the checks compare
--  it with values worked from the datasheet in floating point.
with Ada.Text_IO;      use Ada.Text_IO;
with Host_Clock;
with Keel.Bus.I2C.Fake;
with Samples;          use Samples;
with Sampler;
with SHT_Model;
with Window;

procedure Sampler_Host is
   package Fake renames Keel.Bus.I2C.Fake;
   package Run is new Sampler (Fake.Signature);
   use Run;
   use Samples.Rings;

   Bus      : Fake.Controller;
   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Img (N : Long_Long_Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N >= 0 then S (S'First + 1 .. S'Last) else S);
   end Img;

   --  Hundredths as "23.45"
   function Fixed (C : Integer) return String is
      A  : constant Natural := abs C;
      Fr : constant String := Img (Long_Long_Integer (A mod 100));
   begin
      return (if C < 0 then "-" else "")
        & Img (Long_Long_Integer (A / 100)) & "."
        & (if Fr'Length = 1 then "0" & Fr else Fr);
   end Fixed;

   --  The datasheet's formulas, in floating point (4.6)
   function Want_T (Raw : Natural) return Float is
     (-45.0 + 175.0 * Float (Raw) / 65_535.0);
   function Want_RH (Raw : Natural) return Float is
     (-6.0 + 125.0 * Float (Raw) / 65_535.0);

   procedure Run_For
     (S : in out Run.State; Q : in out Ring; Ms : Natural) is
   begin
      for I in 1 .. Ms loop
         Host_Clock.Now := Host_Clock.Now + 1;
         Step (S, Bus, Q);
      end loop;
   end Run_For;

   procedure Counts
     (S : Run.State; Q : Ring; Label : String) is
   begin
      Put_Line (Label & ": pushed" & Pushed (S)'Image
                & ", dropped" & Dropped (S)'Image
                & ", rejected" & Rejected (S)'Image
                & ", restarts" & Restarts (S)'Image
                & ", queued" & Length (Q)'Image);
   end Counts;

   procedure Show (X : Sample) is
   begin
      Put_Line ("reading: t=" & Img (Long_Long_Integer (X.At_Ms))
                & " ms, T=" & Fixed (X.T) & " C, RH=" & Fixed (X.RH)
                & " %");
   end Show;

   X : Sample;
begin
   Fake.Open (Bus, 400_000);
   SHT_Model.Attach;

   declare
      S : Run.State;
      Q : Ring;
   begin
      Put_Line ("-- a reading every second");
      Run_For (S, Q, 3_500);
      Counts (S, Q, "after 3.5 s");
      Check ("four readings queued, at 1, 1001, 2001 and 3001 ms",
             Length (Q) = 4 and then Pushed (S) = 4);
      Pop (Q, X);
      Show (X);
      Check ("the oldest reading was taken at 1 ms", X.At_Ms = 1);
      Check ("temperature within 0.01 C of the datasheet formula",
             abs (Float (X.T) / 100.0 - Want_T (SHT_Model.T_Raw))
             < 0.01);
      Check ("humidity within 0.01 % of the datasheet formula",
             abs (Float (X.RH) / 100.0 - Want_RH (SHT_Model.RH_Raw))
             < 0.01);
      Check ("one measurement a period", SHT_Model.Measures = 4);

      Put_Line ("-- nobody reads: the queue fills");
      Run_For (S, Q, 20_000);
      Counts (S, Q, "after 23.5 s");
      Check ("the queue holds its capacity", Length (Q) = Capacity);
      Check ("the surplus is dropped and counted",
             Pushed (S) = 1 + Run.Counter (Capacity)
             and then Pushed (S) + Dropped (S) = 24);

      Put_Line ("-- the window empties the queue");
      declare
         Sum : Window.Summary;
      begin
         Window.Drain (Q, Sum);
         Put_Line ("window: count" & Sum.Count'Image & ", from t="
                   & Img (Long_Long_Integer (Sum.First)) & " ms, min "
                   & Fixed (Sum.Min) & ", mean " & Fixed (Sum.Mean)
                   & ", max " & Fixed (Sum.Max) & " C");
         Check ("a full window", Sum.Count = Capacity);
         Check ("the queue is empty", Is_Empty (Q));
         Check ("equal readings: min = mean = max",
                Sum.Min = Sum.Mean and then Sum.Mean = Sum.Max);
      end;
   end;

   declare
      S   : Run.State;
      Q   : Ring;
      Sum : Window.Summary;
   begin
      Put_Line ("-- a rising temperature");
      for K in 1 .. 8 loop
         SHT_Model.T_Raw := 16#6000# + K * 16#100#;
         Run_For (S, Q, 1_000);
      end loop;
      Counts (S, Q, "after 8 s");
      Window.Drain (Q, Sum);
      Put_Line ("window: count" & Sum.Count'Image & ", min "
                & Fixed (Sum.Min)
                & ", mean " & Fixed (Sum.Mean) & ", max "
                & Fixed (Sum.Max) & " C");
      Check ("the window sees the rise",
             Sum.Count >= 7 and then Sum.Min < Sum.Mean
             and then Sum.Mean < Sum.Max);
   end;

   declare
      S : Run.State;
      Q : Ring;
   begin
      Put_Line ("-- three measurements with a bad checksum");
      SHT_Model.Spoil := 3;
      Run_For (S, Q, 5_000);
      Counts (S, Q, "after 5 s");
      Check ("three rejected, the rest queued",
             Rejected (S) = 3 and then Pushed (S) >= 1);
   end;

   declare
      S : Run.State;
      Q : Ring;
   begin
      Put_Line ("-- a sensor too slow to wait for");
      SHT_Model.Measure_Ms := 80;
      Run_For (S, Q, 500);
      Counts (S, Q, "after 0.5 s");
      Check ("nothing queued, measurements given up on",
             Length (Q) = 0 and then Restarts (S) >= 8);
      SHT_Model.Measure_Ms := 8;
   end;

   declare
      S : Run.State;
      Q : Ring;
   begin
      Put_Line ("-- the sensor unplugged, then plugged back in");
      SHT_Model.Detach;
      Run_For (S, Q, 3_000);
      Counts (S, Q, "unplugged, 3 s");
      Check ("every attempt rejected",
             Rejected (S) >= 3 and then Pushed (S) = 0);
      SHT_Model.Attach;
      Run_For (S, Q, 2_000);
      Counts (S, Q, "back in, 2 s more");
      Check ("readings resume", Pushed (S) >= 1);
   end;

   if Failures = 0 then
      Put_Line ("sampler_host: all checks passed");
   else
      Put_Line ("sampler_host:" & Failures'Image & " FAILED");
      raise Program_Error;
   end if;
end Sampler_Host;
