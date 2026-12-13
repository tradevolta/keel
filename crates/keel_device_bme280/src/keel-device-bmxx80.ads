--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Bmxx80 (experimental): the parts of Bosch's BMx280
--  sensors that need no bus, after nanoFramework's Iot.Device.Bmxx80:
--  its Sampling, Bmx280PowerMode, FilteringMode and StandbyTime, the
--  register values they make, the measurement time, and the units a
--  reading is given in. From the BME280 datasheet,
--  BST-BME280-DS001-24, revision 1.24. Proved with SPARK.
with Interfaces;
with Keel.Time;

package Keel.Device.Bmxx80
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   subtype Byte is Interfaces.Unsigned_8;

   --  SDO to VDDIO is 0x77, SDO to GND 0x76 (6.2)
   Default_I2c_Address : constant := 16#77#;
   Secondary_I2c_Address : constant := 16#76#;

   --  The register map (5.3, Table 18)
   Reg_Calib_1 : constant Byte := 16#88#; --  0x88 .. 0xA1
   Reg_Id : constant Byte := 16#D0#;
   Reg_Reset : constant Byte := 16#E0#;
   Reg_Calib_2 : constant Byte := 16#E1#; --  0xE1 .. 0xE7
   Reg_Ctrl_Hum : constant Byte := 16#F2#;
   Reg_Status : constant Byte := 16#F3#;
   Reg_Ctrl_Meas : constant Byte := 16#F4#;
   Reg_Config : constant Byte := 16#F5#;
   Reg_Data : constant Byte := 16#F7#; --  0xF7 .. 0xFE
   Bme280_Id : constant Byte := 16#60#;
   Reset_Word : constant Byte := 16#B6#;
   --  status: measuring[3] (5.4.4)
   Measuring_Bit : constant Byte := 2#1000#;

   --  Sampling: osrs_x is its position, skipped to x16 (Tables 20,
   --  23 and 24)
   type Sampling is
     (Skipped,
      Ultra_Low_Power,
      Low_Power,
      Standard,
      High_Resolution,
      Ultra_High_Resolution);

   --  Bmx280PowerMode: mode[1:0] 00, 01 and 11 (Table 25)
   type Power_Mode is (Sleeping, Forced, Normal);

   --  FilteringMode: filter[2:0] is its position (Table 28)
   type Filtering_Mode is (Off, X2, X4, X8, X16);

   --  StandbyTime: t_sb[2:0] is its position (Table 27)
   type Standby_Time is
     (Ms0_5, Ms62_5, Ms125, Ms250, Ms500, Ms1000, Ms10, Ms20);

   function Code (S : Sampling) return Byte is
     (Byte (Sampling'Pos (S)));

   function Mode_Code (M : Power_Mode) return Byte is
     (case M is
        when Sleeping => 0,
        when Forced => 1,
        when Normal => 3);

   --  ctrl_meas (5.4.5): osrs_t[7:5], osrs_p[4:2], mode[1:0]
   function Ctrl_Meas (T, P : Sampling; M : Power_Mode) return Byte
   is (Code (T) * 32 + Code (P) * 4 + Mode_Code (M));

   --  ctrl_hum (5.4.3): osrs_h[2:0]. It takes effect at the next
   --  write of ctrl_meas.
   function Ctrl_Hum (H : Sampling) return Byte is (Code (H));

   --  config (5.4.6): t_sb[7:5], filter[4:2], spi3w_en[0] = 0
   function Config (Sb : Standby_Time; F : Filtering_Mode) return Byte
   is (Byte (Standby_Time'Pos (Sb)) * 32
       + Byte (Filtering_Mode'Pos (F)) * 4);

   function Factor (S : Sampling) return Natural is
     (case S is
        when Skipped => 0,
        when Ultra_Low_Power => 1,
        when Low_Power => 2,
        when Standard => 4,
        when High_Resolution => 8,
        when Ultra_High_Resolution => 16);

   --  The longest measurement, in microseconds (9.1): 1.25 ms, plus
   --  2.3 ms a temperature sample, plus 2.3 ms a pressure or humidity
   --  sample and 0.575 ms for each of the two that is measured
   function Measurement_Duration (T, P, H : Sampling)
     return Keel.Time.Time_Span
   is (Keel.Time.Time_Span
         (1_250 + 2_300 * Factor (T)
          + (if P = Skipped then 0 else 2_300 * Factor (P) + 575)
          + (if H = Skipped then 0 else 2_300 * Factor (H) + 575)))
     with Post => Measurement_Duration'Result in 1_250 .. 112_550;

   --  A raw 20-bit reading from its msb, lsb and xlsb[7:4] (5.4.7,
   --  5.4.8)
   subtype Raw_20 is Natural range 0 .. 2**20 - 1;
   function To_Raw_20 (Msb, Lsb, Xlsb : Byte) return Raw_20 is
     (Natural (Msb) * 4_096 + Natural (Lsb) * 16
      + Natural (Xlsb) / 16);

   --  Units: hundredths of a degree, whole pascals, hundredths of a
   --  percent. Q24.8 pascals and Q22.10 percent are what the
   --  datasheet's formulas give (4.2.3).
   subtype Q24_8 is Long_Long_Integer range 0 .. 2**32 - 1;
   subtype Q22_10 is Natural range 0 .. 102_400;
   subtype Centi_Percent is Natural range 0 .. 10_000;

   function To_Pascals (Q : Q24_8) return Natural is
     (Natural ((Q + 128) / 256))
     with Post => To_Pascals'Result <= 2**24;

   function To_Centi_Percent (Q : Q22_10) return Centi_Percent is
     ((Q * 100 + 512) / 1_024);

   --  Bme280ReadResult: each value, and whether it was measured
   type Read_Result is record
      Temperature : Integer := 0;
      Temperature_Valid : Boolean := False;
      Pressure : Natural := 0;
      Pressure_Valid : Boolean := False;
      Humidity : Centi_Percent := 0;
      Humidity_Valid : Boolean := False;
   end record;
end Keel.Device.Bmxx80;
