--  SPDX-License-Identifier: Apache-2.0
--  Keel's Jorvik seam on the NUCLEO-G474RE: a periodic task, a
--  double buffer and an event, with a report once a second on RTT.
with Demo_Tasks;
with Keel.Exec.Jorvik;
with Keel.Time;
with Keel.Time.Jorvik;
with Keel.Trace;

procedure Tasks_Demo is
   pragma Priority (1);   --  the main program is the lowest task
   use type Keel.Time.Time;

   Item : Demo_Tasks.Samples.Element_Access;
   Got  : Boolean;
   S    : Keel.Exec.Jorvik.Statistics;
begin
   Keel.Trace.Initialize;
   Demo_Tasks.Start;
   loop
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + 1_000_000);
      Demo_Tasks.Samples.Acquire (Item, Got);
      if Got then
         Keel.Trace.Put_Line ("sample" & Item.Seq'Image & " ="
                              & Item.Value'Image);
         Demo_Tasks.Samples.Release;
      end if;
      S := Demo_Tasks.Sampler_Stats;
      Keel.Trace.Put_Line ("releases" & S.Releases'Image & ", overruns"
                           & S.Overruns'Image & ", longest run"
                           & S.Longest_Run'Image & " us, alarms"
                           & Demo_Tasks.Alarms'Image);
   end loop;
end Tasks_Demo;
