--  SPDX-License-Identifier: Apache-2.0
--  The station's commands, beside Chapter 15's keelsh in Volume 1:
--  "sensors" shows the last readings and how each device answered;
--  "i2c" scans the bus, reads and writes registers, clears the bus,
--  and breaks it on purpose to show the clear working.
package I2C_Commands is
   procedure Register;
end I2C_Commands;
