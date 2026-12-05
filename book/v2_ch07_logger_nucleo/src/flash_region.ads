--  SPDX-License-Identifier: Apache-2.0
--  The settings' two pages: the last 4 KB of bank 2. The program
--  runs from bank 1 while they are erased.
with Keel.Flash.STM32G4;

package Flash_Region is new Keel.Flash.STM32G4.Region
  (First => 126, Count => 2);
