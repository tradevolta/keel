package Loop_Job is new Keel.Exec.Jorvik.Periodic
  (Period => Control_Period, Job => Motor_Control.Control_Job);
package Watch_Job is new Keel.Exec.Jorvik.Periodic
  (Period => Supervisor_Period,
   Job => Standard.Supervisor.Supervisor_Job);

--  Core 1 has the loop to itself; the console, the bus and the
--  interrupts are on core 0
task Control_Task
  with Priority => Control_Priority, CPU => 2, Storage_Size => 2_048;
task Supervisor_Task
  with Priority => Supervisor_Priority, CPU => 1,
       Storage_Size => 4_096;

task body Control_Task is
begin
   --  The DWT is each core's own: count this core's cycles
   Motor_IO.Start_Cycle_Counter;
   Loop_Job.Run;
end Control_Task;

task body Supervisor_Task is
begin
   Watch_Job.Run;
end Supervisor_Task;
