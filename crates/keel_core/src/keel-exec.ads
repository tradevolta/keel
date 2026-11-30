--  SPDX-License-Identifier: Apache-2.0
--  Keel.Exec, the third piece of the kernel seam, after Keel.Sync and
--  Keel.Time: work that runs on a schedule. A backend turns a
--  procedure and a period into a job that the system runs again and
--  again. The bare backend is the program's main loop, which polls.
--  The Jorvik backend, Keel.Exec.Jorvik, gives each job a task.
--  The children are SPARK and have no hardware: Schedule is when a
--  job is next due, Load how busy it is, Stack how deep it went.
package Keel.Exec
  with Pure, No_Elaboration_Code_All
is
   --  What a backend gives each periodic job. Start releases it:
   --  the first run is one phase after Start. Releases counts runs
   --  begun and Overruns the releases skipped because a run ended
   --  after the next one was due.
   generic
      with procedure Start;
      with function Releases return Natural;
      with function Overruns return Natural;
   package Periodic_Signature is
   end Periodic_Signature;
end Keel.Exec;
