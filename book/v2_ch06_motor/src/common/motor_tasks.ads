--  SPDX-License-Identifier: Apache-2.0
--  The tasks: the control loop on core 1 at 1 kHz, the supervisor
--  on core 0 every 10 ms. Rate monotonic: the shorter period has
--  the higher priority. The bodies are the board's.
with Keel.Exec.Jorvik;
with Motor_Control;

package Motor_Tasks is
   Control_Priority : constant := Motor_Control.Control_Priority;
   Supervisor_Priority : constant := 20;

   procedure Start;

   type Task_Name is (Control, Supervisor);

   type Info is record
      CPU : Positive;
      Priority : Natural;
      Period_Us : Natural;
      Stats : Keel.Exec.Jorvik.Statistics;
   end record;

   function Describe (Which : Task_Name) return Info;
   --  Start the longest runs and the lateness over
   procedure Clear;
end Motor_Tasks;
