--  SPDX-License-Identifier: Apache-2.0
--  The crash log's sector: 4 KB, 64 dumps, just below the two that
--  Chapter 7's settings use at the end of the 4 MB flash
with Keel.Flash.RP2350;

package Crash_Region is new Keel.Flash.RP2350.Region
  (First => 1_021, Count => 1);
