--  SPDX-License-Identifier: Apache-2.0
--  The pipeline's program: Volume 1's keelsh on the console, the
--  sampler and the filter in tasks of their own, two cores.
with Board;
with Bridges;
with Commands;
with Console_Log;     use Console_Log;
with Console_Shell;
with Keel;            use Keel;
with Keel.Time;
with Keel.Time.Jorvik;
with Pipeline_Commands;
with Pipeline_Display;
with Pipeline_Tasks;
with Sensors;
with Task_Stats;

procedure Sensor_Pipeline is
   --  Below both tasks, so that they run first on their core
   pragma Priority (1);

   use type Keel.Time.Time;

   Found  : Natural;
   Screen : Status;
begin
   Board.Initialize;
   Task_Stats.Register (Task_Stats.Console);
   Commands.Register_All;
   Pipeline_Commands.Register;
   Sensors.Open (Found);
   Pipeline_Display.Initialize (Screen);
   Bridges.Prepare;
   Console_Shell.Start ("pipeline, keel " & Keel.Version & " on "
                        & Board.Name & ", two cores");
   if Found < 2 then
      Log.Warn ("sensors: " & Natural'Image (Found) & " of 2");
   end if;
   if Screen /= Ok then
      Log.Error ("display: " & Screen'Image);
   end if;
   Pipeline_Tasks.Start;
   loop
      Console_Shell.Poll;
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + 2_000);
   end loop;
end Sensor_Pipeline;
