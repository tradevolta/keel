--  SPDX-License-Identifier: Apache-2.0
--  The instances GNATprove proves, besides Keel.HIL and
--  Keel.FS.Crash, which need none
with Keel.FS.Crash_Log;
with Keel.Test.TAP;
with Stubs;

package Proved
  with SPARK_Mode
is
   --  The stub prints nothing, so Note and Finish do nothing here
   pragma Warnings (Off, "subprogram * has no effect");
   package TAP is new Keel.Test.TAP (Stubs.Put_Line);
   pragma Warnings (On, "subprogram * has no effect");
   package Log is new Keel.FS.Crash_Log (Stubs.Region);
end Proved;
