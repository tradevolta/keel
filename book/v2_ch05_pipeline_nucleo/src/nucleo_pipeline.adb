--  SPDX-License-Identifier: Apache-2.0
--  The pipeline on the NUCLEO: the same two jobs in two tasks on one
--  core, the numbers of Chapter 5's "tasks" and "pipe" commands once a
--  second over RTT.
with Keel.Time;
with Keel.Time.Jorvik;
with Keel.Trace;
with Pipeline;
with Pipeline_Scene;
with Pipeline_Tasks;
with Task_Stats;

procedure Nucleo_Pipeline is
   pragma Priority (1);
   use type Keel.Time.Time;

   function Image (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Image;

   procedure Report is
      F : constant Pipeline.Filtered := Pipeline.Latest;
   begin
      Keel.Trace.Put_Line
        ("sample " & Image (F.Seq) & ": "
         & Pipeline_Scene.Fixed (F.Centi_C, 2, 2) & " C, "
         & Pipeline_Scene.Fixed (F.Centi_RH, 1, 2) & " %, "
         & Image (F.Pascals) & " Pa, " & Image (F.Spikes) & " spikes, "
         & Image (Pipeline.Lost) & " lost");
      for T in Task_Stats.Task_Name loop
         declare
            R : constant Task_Stats.Report := Task_Stats.Get (T);
         begin
            Keel.Trace.Put_Line
              ("  " & T'Image & ": stack " & Image (R.Stack_Used) & "/"
               & Image (R.Stack_Size) & ", load " & Image (R.Load)
               & " per mille, peak " & Image (R.Peak));
         end;
      end loop;
   end Report;
begin
   Keel.Trace.Initialize;
   Task_Stats.Register (Task_Stats.Console);
   Pipeline_Tasks.Start;
   loop
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + 1_000_000);
      Report;
   end loop;
end Nucleo_Pipeline;
