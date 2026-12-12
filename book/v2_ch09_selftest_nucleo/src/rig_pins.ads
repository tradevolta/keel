--  SPDX-License-Identifier: Apache-2.0
--  Chapter 16's NUCLEO board offers keelsh no output pin, so the
--  self-test skips its LED checks here
package Rig_Pins is
   Has_LED : constant Boolean := False;
   LED : constant String := "";
end Rig_Pins;
