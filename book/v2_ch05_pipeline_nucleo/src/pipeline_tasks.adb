--  SPDX-License-Identifier: Apache-2.0
with Keel.Exec.Jorvik.Periodic;
with Pipeline;

package body Pipeline_Tasks is
   Period : constant := Pipeline.Period_Us;

   package Sample is new Keel.Exec.Jorvik.Periodic
     (Period => Period, Job => Pipeline.Sample_Job);
   package Filter is new Keel.Exec.Jorvik.Periodic
     (Period => Period, Phase => Period / 2, Job => Pipeline.Filter_Job);

   Sampler_Priority : constant := 30;
   Filter_Priority  : constant := 20;

   --  One core: no CPU aspect, and the priorities alone decide
   task Sampler_Task
     with Priority => Sampler_Priority, Storage_Size => 3_072;
   task Filter_Task
     with Priority => Filter_Priority, Storage_Size => 3_072;

   task body Sampler_Task is
   begin
      Task_Stats.Register (Task_Stats.Sampler);
      Sample.Run;
   end Sampler_Task;

   task body Filter_Task is
   begin
      Task_Stats.Register (Task_Stats.Filter);
      Filter.Run;
   end Filter_Task;

   procedure Start is
   begin
      Sample.Start;
      Filter.Start;
   end Start;

   function Describe (Which : Task_Stats.Task_Name) return Info is
     (case Which is
        when Task_Stats.Sampler =>
          (1, Sampler_Priority, Period, Sample.Statistics),
        when Task_Stats.Filter =>
          (1, Filter_Priority, Period, Filter.Statistics),
        when Task_Stats.Console => (1, 1, 0, (others => <>)));
end Pipeline_Tasks;
