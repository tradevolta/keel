--  SPDX-License-Identifier: Apache-2.0
with Commands;        use Commands;
with Console_Shell;   use Console_Shell;
with Keel;           use Keel;
with Keel.CLI.Words;  use Keel.CLI.Words;
with Keel.Sync.Double_Buffer;
with Pipeline;
with Pipeline_Display;
with Pipeline_Tasks;
with Sensors;
with Task_Stats;
with Text;

package body Pipeline_Commands is
   --  A share in thousandths as a percentage with one decimal
   function Share (V : Natural) return String is (Text.Fixed (V, 1, 1) & "%");

   function Pad (S : String; Width : Positive) return String is
     (if S'Length >= Width then S
      else S & String'(1 .. Width - S'Length => ' '));

   procedure Tasks_Command (Args : Arguments) is
      pragma Unreferenced (Args);
   begin
      Put_Line ("task      cpu prio stack used/size   load  peak  runs"
                & " over");
      for T in Task_Stats.Task_Name loop
         declare
            R : constant Task_Stats.Report := Task_Stats.Get (T);
            I : constant Pipeline_Tasks.Info := Pipeline_Tasks.Describe (T);
         begin
            Put_Line
              (Pad (Text.Lower (T'Image), 10) & Image (I.CPU) & "   "
               & Pad (Image (I.Priority), 5)
               & Pad (Image (R.Stack_Used) & "/" & Image (R.Stack_Size),
                      13)
               & Pad (Share (R.Load), 7) & Pad (Share (R.Peak), 6)
               & (if I.Period_Us = 0 then "-"
                  else Image (Natural (I.Stats.Releases)) & "  "
                       & Image (Natural (I.Stats.Overruns))));
         end;
      end loop;
   end Tasks_Command;

   procedure Pipe_Command (Args : Arguments) is
      pragma Unreferenced (Args);
      F : constant Pipeline.Filtered := Pipeline.Latest;
      B : constant Keel.Sync.Double_Buffer.State := Pipeline.Buffer.Counts;
   begin
      Put_Line ("sensors: " & Sensors.Name);
      Put_Line ("sample:  " & Image (F.Seq) & ", "
                & Image (Natural (B.Written)) & " made, "
                & Image (Natural (B.Taken)) & " taken, "
                & Image (Natural (B.Lost)) & " lost");
      Put_Line ("filtered: " & Text.Fixed (F.Centi_C, 2) & " C, "
                & Text.Fixed (F.Centi_RH, 1, 2) & " %, "
                & Text.Fixed (F.Pascals, 2) & " hPa, "
                & Image (F.Spikes) & " spikes");
      Put_Line ("screen:  " & Pipeline_Display.Name & ", "
                & Image (Pipeline.Frames) & " frames, drawn in "
                & Image (Pipeline_Display.Draw_Us) & " us");
      Put_Line ("bus:     " & Image (Sensors.Recoveries) & " recoveries");
   end Pipe_Command;

   procedure Register is
      procedure Add (Name, Usage : String; Run : not null Handler) is
         Stat : Keel.Status;
      begin
         Console_Shell.Register (Name, Usage, Run, Stat);
         pragma Assert (Stat = Keel.Ok);
      end Add;
   begin
      Add ("tasks", "tasks", Tasks_Command'Access);
      Add ("pipe", "pipe", Pipe_Command'Access);
   end Register;
end Pipeline_Commands;
