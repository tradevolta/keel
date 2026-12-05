--  SPDX-License-Identifier: Apache-2.0
--  The settings' two sectors: the last 8 KB of the Pico 2 W's 4 MB
--  flash, far past the program
with Keel.Flash.RP2350;

package Flash_Region is new Keel.Flash.RP2350.Region
  (First => 1_022, Count => 2);
