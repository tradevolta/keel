--  SPDX-License-Identifier: Apache-2.0
--  Crash dumps in flash: Arm makes sure the log has a free slot and
--  sets Keel.Startup.On_Fault, whose hook saves the dump and reboots
with Crash_Region;
with Keel.FS.Crash_Log;

package Crash_Store is
   package Log is new Keel.FS.Crash_Log (Crash_Region.Signature);

   --  Print the dumps the log holds; clear it if it is full; set the
   --  hook. Stat is not Ok if the region can't be used.
   procedure Arm (Ok : out Boolean);

   --  One line per dump, the oldest first
   procedure Show;
end Crash_Store;
