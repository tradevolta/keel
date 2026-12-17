--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.VEML7700 (experimental): Vishay's VEML7700 ambient
--  light sensor, the parts that need no bus. The settings (gain,
--  integration time), the search for a setting that suits the light
--  and the lux arithmetic with its correction above 1000 lx are
--  Keel.Drivers.VEML7700's, proved there; this adds the address and a
--  reading. nanoFramework has no VEML7700 binding; the shape is its
--  other light sensors'. From datasheet rev. 1.8 (document 84286) and
--  application note 84323.
with Keel.Drivers.VEML7700;

package Keel.Device.VEML7700
  with Pure, SPARK_Mode
is
   --  The part has one address (datasheet, I2C interface)
   Default_I2C_Address : constant := 16#10#;

   subtype Setting is Keel.Drivers.VEML7700.Setting;
   subtype Milli_Lux is Keel.Drivers.VEML7700.Milli_Lux;
   subtype Count is Keel.Drivers.VEML7700.Count;

   --  A reading: lux in thousandths, the raw count, and the setting
   --  it was taken at
   type Reading is record
      Illuminance : Milli_Lux := 0;
      Counts : Count := 0;
   end record;
end Keel.Device.VEML7700;
