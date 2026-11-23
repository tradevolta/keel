--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.BME280: Bosch Sensortec's pressure, temperature and
--  humidity sensor (datasheet BST-BME280-DS001-23, revision 1.23).
--  The chip measures raw values and leaves the arithmetic to the
--  reader: each part carries its own calibration words, and the
--  datasheet's compensation formulas (4.2.3) turn raw values into
--  degrees, pascals and percent. Those formulas are here in SPARK,
--  proved free of overflow for every calibration a part can hold.
--  This package is the chip's registers and the arithmetic, which
--  the host tests can call with no bus at all; the child
--  Keel.Drivers.BME280.I2C is the part on an I2C bus.
with Interfaces;
with Keel.Bus.I2C; use Keel.Bus.I2C;

package Keel.Drivers.BME280
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;

   --  SDO to VDDIO, as on Adafruit's board; SDO to GND is 0x76 (6.2)
   Default_Address : constant Device_Address := 16#77#;
   Other_Address   : constant Device_Address := 16#76#;

   --  The register map (5.3, Table 18)
   Reg_Calib_1  : constant Byte := 16#88#;  --  0x88 .. 0xA1
   Reg_Id       : constant Byte := 16#D0#;
   Reg_Calib_2  : constant Byte := 16#E1#;  --  0xE1 .. 0xE7
   Reg_Ctrl_Hum : constant Byte := 16#F2#;
   Reg_Status   : constant Byte := 16#F3#;
   Reg_Ctrl     : constant Byte := 16#F4#;
   Reg_Data     : constant Byte := 16#F7#;  --  0xF7 .. 0xFE
   Chip_Id      : constant Byte := 16#60#;

   --  Weather monitoring (3.5.1, Table 7): forced mode, each value
   --  oversampled once, filter off. ctrl_hum's osrs_h = 001 (5.4.3);
   --  ctrl_meas's osrs_t = 001, osrs_p = 001, mode = 01 (5.4.5).
   Hum_x1        : constant Byte := 2#001#;
   Forced_x1     : constant Byte := 2#001_001_01#;
   --  The longest such measurement, in microseconds (9.1):
   --  1.25 + 2.3 + (2.3 + 0.575) + (2.3 + 0.575) ms
   Measure_Time  : constant := 9_300;

   --  The calibration words (4.2.2, Table 16)
   subtype U16 is Integer range 0 .. 65_535;
   subtype S16 is Integer range -32_768 .. 32_767;
   subtype U8  is Integer range 0 .. 255;
   subtype S8  is Integer range -128 .. 127;
   subtype S12 is Integer range -2_048 .. 2_047;
   type Calibration is record
      T1 : U16 := 0;
      T2, T3 : S16 := 0;
      P1 : U16 := 0;
      P2, P3, P4, P5, P6, P7, P8, P9 : S16 := 0;
      H1 : U8 := 0;
      H2 : S16 := 0;
      H3 : U8 := 0;
      H4, H5 : S12 := 0;
      H6 : S8 := 0;
   end record;

   --  The two calibration blocks as read, little-endian words
   subtype Block_1 is Byte_Array (0 .. 25);
   subtype Block_2 is Byte_Array (0 .. 6);
   function Decode (B1 : Block_1; B2 : Block_2) return Calibration;

   --  Raw readings: pressure and temperature 20 bits, humidity 16
   subtype Raw_20 is Integer range 0 .. 2**20 - 1;
   subtype Raw_16 is Integer range 0 .. 2**16 - 1;

   --  The temperature in hundredths of a degree C, and t_fine, the
   --  fine temperature the other two formulas need
   subtype Fine_Temp is Integer range -2**23 .. 2**23;
   subtype Centi_Celsius is Integer range -163_841 .. 163_840;
   procedure Compensate_T
     (Cal  : Calibration;
      ADC  : Raw_20;
      T    : out Centi_Celsius;
      Fine : out Fine_Temp);

   --  The pressure in Q24.8 pascals, 1/256 Pa a count, from the
   --  datasheet's 64-bit formula. Valid is False, and Q24_8 is 0,
   --  where the formula would divide by zero or overflow: never
   --  with a working part's calibration.
   subtype Q24_8_Pa is Long_Long_Integer range 0 .. 2**32 - 1;
   procedure Compensate_P
     (Cal   : Calibration;
      Fine  : Fine_Temp;
      ADC   : Raw_20;
      Q24_8 : out Q24_8_Pa;
      Valid : out Boolean)
     with Post => (if not Valid then Q24_8 = 0);

   --  The humidity in Q22.10 percent, 1/1024 %RH a count, clamped to
   --  0 .. 100 % as the datasheet's formula does
   subtype Q22_10_RH is Integer range 0 .. 102_400;
   procedure Compensate_H
     (Cal   : Calibration;
      Fine  : Fine_Temp;
      ADC   : Raw_16;
      Q22_10 : out Q22_10_RH;
      Valid : out Boolean)
     with Post => (if not Valid then Q22_10 = 0);

   --  What a reading reports: hundredths of a degree, whole pascals,
   --  hundredths of a percent
   type Reading is record
      Centi_C  : Centi_Celsius := 0;
      Pascals  : Natural := 0;
      Centi_RH : Natural range 0 .. 10_000 := 0;
   end record;

end Keel.Drivers.BME280;
