--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.EEPROM_24LC against the model chip: writes split at
--  pages, ACK polling, reads of any length, and a missing chip
package EEPROM_Tests is
   procedure Run (Failures : in out Natural);
end EEPROM_Tests;
