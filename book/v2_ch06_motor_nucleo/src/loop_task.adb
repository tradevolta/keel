--  SPDX-License-Identifier: Apache-2.0
with Keel.Exec.Jorvik.Periodic;
with Motor_Control;
with Motor_IO;

package body Loop_Task is
   package Loop_Job is new Keel.Exec.Jorvik.Periodic
     (Period => Motor_Control.Period_Us,
      Job => Motor_Control.Control_Job);

   task Control_Task
     with Priority => Motor_Control.Control_Priority,
          Storage_Size => 2_048;

   task body Control_Task is
   begin
      Motor_IO.Start_Cycle_Counter;
      Loop_Job.Run;
   end Control_Task;

   procedure Start is
   begin
      Loop_Job.Start;
   end Start;

   function Statistics return Keel.Exec.Jorvik.Statistics is
     (Loop_Job.Statistics);
end Loop_Task;
