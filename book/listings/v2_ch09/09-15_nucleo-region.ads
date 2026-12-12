--  SPDX-License-Identifier: Apache-2.0
--  The crash log's page: 2 KB, 32 dumps, in bank 2 just below the
--  two pages Chapter 7's settings use. The program runs from bank 1.
with Keel.Flash.STM32G4;

package Crash_Region is new Keel.Flash.STM32G4.Region
  (First => 125, Count => 1);
