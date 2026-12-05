--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.SD_SPI against the fake card: the start-up of each kind
--  of card, blocks both ways, CRC faults, and FAT through the driver
package SD_Tests is
   procedure Run (Failures : in out Natural);
end SD_Tests;
