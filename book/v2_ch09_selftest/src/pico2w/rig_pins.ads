--  SPDX-License-Identifier: Apache-2.0
--  The pin the self-test drives and reads back: the Pico 2 W's LED
--  pin as keelsh names it, wired to the tester's GP2 on the rig
package Rig_Pins is
   Has_LED : constant Boolean := True;
   LED : constant String := "15";
end Rig_Pins;
