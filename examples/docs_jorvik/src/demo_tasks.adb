--  SPDX-License-Identifier: Apache-2.0
with Keel.Exec.Jorvik.Periodic;
with Keel.Sync.Jorvik;

package body Demo_Tasks is
   Limit : constant := 900;

   Over      : Keel.Sync.Jorvik.Event;   --  at library level, as it must be
   Seq       : Natural := 0;
   Alarm_Count : Natural := 0 with Atomic;

   --  The job: runs once a period in Sampler_Task
   procedure Take_Sample is
      Slot    : constant Samples.Element_Access := Samples.Claim;
      Swapped : Boolean;
   begin
      Seq := Seq + 1;
      Slot.all := (Seq => Seq, Value => (Seq * 37) mod 1_000);  --  a fake sensor
      Samples.Publish (Swapped);
      if Slot.Value > Limit then
         Keel.Sync.Jorvik.Signal (Over);
      end if;
   end Take_Sample;

   package Sampler is new Keel.Exec.Jorvik.Periodic
     (Period => 100_000, Job => Take_Sample);   --  microseconds

   --  The tasks are the program's: their priority and stack are static
   task Sampler_Task with Priority => 20, Storage_Size => 2_048;
   task Alarm_Task with Priority => 10, Storage_Size => 2_048;

   task body Sampler_Task is
   begin
      Sampler.Run;   --  never returns
   end Sampler_Task;

   task body Alarm_Task is
   begin
      loop
         Keel.Sync.Jorvik.Wait (Over);   --  queued by the runtime, not spinning
         Alarm_Count := Alarm_Count + 1;
      end loop;
   end Alarm_Task;

   procedure Start is
   begin
      Sampler.Start;
   end Start;

   function Sampler_Stats return Keel.Exec.Jorvik.Statistics is
     (Sampler.Statistics);
   function Alarms return Natural is (Alarm_Count);
end Demo_Tasks;
