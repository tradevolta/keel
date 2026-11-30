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
