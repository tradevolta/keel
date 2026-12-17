--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.INA219 (experimental): the parts of TI's INA219
--  current and power monitor that need no bus, after nanoFramework's
--  Iot.Device.Adc.Ina219: its bus voltage range, PGA sensitivity, ADC
--  resolution or averaging and operating mode as a Settings record,
--  and the configuration word they make. The arithmetic (shunt and
--  bus voltage, calibration, current and power) is
--  Keel.Drivers.INA219's. From the datasheet SBOS448G. Proved with
--  SPARK.
package Keel.Device.INA219
  with Pure, SPARK_Mode
is
   --  A1 and A0 to GND is 0x40; the 16 straps give 0x40 .. 0x4F
   --  (Table 1)
   Default_I2C_Address : constant := 16#40#;

   --  Ina219BusVoltageRange: BRNG, bit 13 (Figure 19)
   type Bus_Voltage_Range is (Range_16V, Range_32V);

   --  Ina219PgaSensitivity: PG1 PG0, bits 12 and 11 (Table 4)
   type PGA_Sensitivity is
     (Plus_Minus_40mV, Plus_Minus_80mV, Plus_Minus_160mV,
      Plus_Minus_320mV);

   --  Ina219AdcResolutionOrSamples: BADC or SADC (Table 5)
   type ADC_Resolution_Or_Samples is
     (Bits_9, Bits_10, Bits_11, Bits_12,
      Samples_2, Samples_4, Samples_8, Samples_16, Samples_32,
      Samples_64, Samples_128);

   function ADC_Code (A : ADC_Resolution_Or_Samples) return Natural is
     (case A is
        when Bits_9 => 2#0000#,
        when Bits_10 => 2#0001#,
        when Bits_11 => 2#0010#,
        when Bits_12 => 2#0011#,
        when Samples_2 => 2#1001#,
        when Samples_4 => 2#1010#,
        when Samples_8 => 2#1011#,
        when Samples_16 => 2#1100#,
        when Samples_32 => 2#1101#,
        when Samples_64 => 2#1110#,
        when Samples_128 => 2#1111#)
     with Post => ADC_Code'Result <= 15;

   --  Ina219OperatingMode: MODE3 .. MODE1 is its position (Table 6)
   type Operating_Mode is
     (Power_Down, Shunt_Triggered, Bus_Triggered,
      Shunt_And_Bus_Triggered, ADC_Off, Shunt_Continuous,
      Bus_Continuous, Shunt_And_Bus_Continuous);

   --  The defaults are the reset value, 0x399F
   type Settings is record
      Bus_Range : Bus_Voltage_Range := Range_32V;
      Gain : PGA_Sensitivity := Plus_Minus_320mV;
      Bus_ADC : ADC_Resolution_Or_Samples := Bits_12;
      Shunt_ADC : ADC_Resolution_Or_Samples := Bits_12;
      Mode : Operating_Mode := Shunt_And_Bus_Continuous;
   end record;

   subtype Word is Natural range 0 .. 2**16 - 1;

   --  The configuration register (Figure 19)
   function Config_Word (S : Settings) return Word is
     (Bus_Voltage_Range'Pos (S.Bus_Range) * 2**13
      + PGA_Sensitivity'Pos (S.Gain) * 2**11
      + ADC_Code (S.Bus_ADC) * 2**7 + ADC_Code (S.Shunt_ADC) * 2**3
      + Operating_Mode'Pos (S.Mode))
     with Post => Config_Word'Result < 2**14;

   --  RST, bit 15: back to the reset values
   Reset_Word : constant Word := 16#8000#;

   --  The current register's step, chosen by the application, and the
   --  shunt (the ranges Keel.Drivers.INA219 takes)
   subtype Current_LSB_Microamps is Positive range 1 .. 1_000;
   subtype Shunt_Milliohms is Positive range 1 .. 10_000;
end Keel.Device.INA219;
