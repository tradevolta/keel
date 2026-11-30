--  SPDX-License-Identifier: Apache-2.0
--  Keel.Time.Jorvik: the seam's clock on Ada.Real_Time. Time starts
--  at zero when this package is elaborated, and counts microseconds
--  like Keel.Time.Bare. Wait_Until is a delay until, so the task is
--  queued by the runtime and the processor is free for others.
with Ada.Real_Time;

package Keel.Time.Jorvik
is
   function Clock return Keel.Time.Time;
   procedure Wait_Until (Deadline : Keel.Time.Time);

   --  The runtime's own time for a Keel time, for tasks that
   --  say delay until themselves
   function To_Real_Time (T : Keel.Time.Time) return Ada.Real_Time.Time;
end Keel.Time.Jorvik;
