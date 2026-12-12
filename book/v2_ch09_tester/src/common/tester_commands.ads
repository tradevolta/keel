--  SPDX-License-Identifier: Apache-2.0
--  The tester's commands. Each answers with one line the rig's runner
--  reads with Keel.HIL.Parse_Reply: "ok", "ok N" or "err REASON".
package Tester_Commands is
   procedure Register;
end Tester_Commands;
