--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.SHT4x (experimental): the parts of Sensirion's
--  SHT40/41/45 humidity and temperature sensors that need no bus,
--  after nanoFramework's Iot.Device.Sht4x: the addresses, the
--  measurement and reset times, and a reading in Keel's units. The
--  CRC and the conversions are Keel.Drivers.SHT4x's, already proved
--  (its CRC against Sensirion's bit-by-bit definition). From the
--  datasheet Keel.Drivers.SHT4x cites (version 7.3).
with Keel.Time;

package Keel.Device.SHT4x
  with Pure, SPARK_Mode
is
   --  SHT40-AD1B, SHT41 and SHT45 answer at 0x44; SHT40-BD1B at 0x45
   Default_I2C_Address : constant := 16#44#;
   Alternate_I2C_Address : constant := 16#45#;

   --  The longest high-repeatability measurement and soft reset, in
   --  microseconds (Table 5)
   Measurement_Time : constant Keel.Time.Time_Span := 8_300;
   Reset_Time : constant Keel.Time.Time_Span := 1_000;

   --  Hundredths of a degree C (-45.00 .. 130.00) and of a percent,
   --  cropped to 0 .. 100.00 as the datasheet advises
   subtype Centi_Celsius is Integer range -4_500 .. 13_000;
   subtype Centi_Percent is Natural range 0 .. 10_000;

   type Reading is record
      Temperature : Centi_Celsius := 0;
      Humidity : Centi_Percent := 0;
   end record;
end Keel.Device.SHT4x;
