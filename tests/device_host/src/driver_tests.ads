--  SPDX-License-Identifier: Apache-2.0
--  The SHT4x, VEML7700, INA219 and 24LC EEPROM bindings on the host:
--  the keel_drivers drivers running on a device handle through
--  Keel.Device.I2C_Bus.Controller_View, against the chip models the
--  driver tests already use (tests/i2c_host's Models,
--  tests/fs_host's Model_24LC) and an INA219 model here.
package Driver_Tests is
   procedure Run (Failures : in out Natural);
end Driver_Tests;
