--  SPDX-License-Identifier: Apache-2.0
--  The telemetry bus's command, beside Chapter 15's keelsh from
--  Volume 1 and Chapter 1's "sensors" and "i2c": "can" shows the
--  controller, its counters and the other nodes, sends a frame,
--  restarts the controller at another rate or in another mode, and
--  runs the loop-back self-test.
package Can_Commands is
   procedure Register;
end Can_Commands;
