--  SPDX-License-Identifier: Apache-2.0
with Keel.DMA.RP2350;
with Keel.Exec.Jorvik.Periodic;
with Pipeline;

package body Pipeline_Tasks is
   Period : constant := Pipeline.Period_Us;

   --  The sampler at the start of each period, the filter half a
   --  period later: the sample is ready by then
   package Sample is new Keel.Exec.Jorvik.Periodic
     (Period => Period, Job => Pipeline.Sample_Job);
   package Filter is new Keel.Exec.Jorvik.Periodic
     (Period => Period, Phase => Period / 2, Job => Pipeline.Filter_Job);

   Sampler_Priority : constant := 30;
   Filter_Priority  : constant := 20;

   --  Each task is bound to a core by name: Jorvik wants the CPU
   --  to be static
   task Sampler_Task
     with Priority => Sampler_Priority, CPU => 1, Storage_Size => 4_096;
   task Filter_Task
     with Priority => Filter_Priority, CPU => 2, Storage_Size => 6_144;

   task body Sampler_Task is
   begin
      Task_Stats.Register (Task_Stats.Sampler);
      Sample.Run;
   end Sampler_Task;

   task body Filter_Task is
   begin
      --  The DMA's interrupt, on this core's controller
      Keel.DMA.RP2350.Enable;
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
          (2, Filter_Priority, Period, Filter.Statistics),
        when Task_Stats.Console => (1, 1, 0, (others => <>)));
end Pipeline_Tasks;
