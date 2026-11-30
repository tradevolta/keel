--  SPDX-License-Identifier: Apache-2.0
--  What each task costs: how much of its core it has used, from the
--  runtime's execution-time clock, and how deep its stack has gone,
--  from the paint Keel.Exec.Stack leaves in the part it has not
--  used yet. A task registers itself once, as the first thing it
--  does; anyone can ask afterwards.
with Keel.Exec.Load;

package Task_Stats is
   type Task_Name is (Sampler, Filter, Console);

   --  Record the caller's stack and start its meter. The free part
   --  of the stack is painted, less a margin for what the caller and
   --  this call themselves still use.
   procedure Register (Which : Task_Name);

   type Report is record
      Known      : Boolean := False;
      Stack_Size : Natural := 0;     --  bytes
      Stack_Used : Natural := 0;     --  the deepest so far, bytes
      Load       : Keel.Exec.Load.Per_Mille := 0;
      Peak       : Keel.Exec.Load.Per_Mille := 0;
   end record;

   --  The meter looks again, so Load is the share since the last
   --  call for this task
   function Get (Which : Task_Name) return Report;
end Task_Stats;
