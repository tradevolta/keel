--  SPDX-License-Identifier: Apache-2.0
with Keel.Exec.Jorvik.Periodic;
with Motor_IO;
with Supervisor;

package body Motor_Tasks is
   Control_Period : constant := Motor_Control.Period_Us;
   Supervisor_Period : constant := 10_000;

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

   procedure Start is
   begin
      Loop_Job.Start;
      Watch_Job.Start;
   end Start;

   function Describe (Which : Task_Name) return Info is
     (case Which is
        when Control =>
          (2, Control_Priority, Control_Period, Loop_Job.Statistics),
        when Supervisor =>
          (1, Supervisor_Priority, Supervisor_Period,
           Watch_Job.Statistics));

   procedure Clear is
   begin
      Loop_Job.Clear;
      Watch_Job.Clear;
      Motor_Control.Clear_Cost;
   end Clear;
end Motor_Tasks;
