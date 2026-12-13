--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.MPU6050 (experimental): the parts of InvenSense's
--  MPU-6050 six-axis IMU that need no bus, after nanoFramework's
--  Iot.Device.Mpu6050: the full-scale ranges, the digital low-pass
--  filter, the sample-rate divider, the standby axes, the register
--  values they make, and the decoding of a 14-byte burst into
--  milli-g, milli-degrees a second and hundredths of a degree.
--
--  Sources: "MPU-6000 and MPU-6050 Product Specification",
--  PS-MPU-6000A-00, revision 3.4 (PS), and "MPU-6000 and MPU-6050
--  Register Map and Descriptions", RM-MPU-6000A-00, revision 4.2
--  (RM). Proved with SPARK.
with Interfaces;

package Keel.Device.MPU6050
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   subtype Byte is Interfaces.Unsigned_8;

   --  AD0 low is 0x68, AD0 high 0x69 (RM, WHO_AM_I; PS, I2C
   --  interface)
   Default_I2C_Address : constant := 16#68#;
   Second_I2C_Address : constant := 16#69#;

   --  The register map (RM, Register Map)
   Reg_Smplrt_Div : constant Byte := 16#19#;
   Reg_Config : constant Byte := 16#1A#;
   Reg_Gyro_Config : constant Byte := 16#1B#;
   Reg_Accel_Config : constant Byte := 16#1C#;
   Reg_Int_Status : constant Byte := 16#3A#;
   Reg_Accel_Xout_H : constant Byte := 16#3B#; --  0x3B .. 0x48
   Reg_Pwr_Mgmt_1 : constant Byte := 16#6B#;
   Reg_Pwr_Mgmt_2 : constant Byte := 16#6C#;
   Reg_Who_Am_I : constant Byte := 16#75#;

   --  WHO_AM_I holds 0x68 whatever AD0 is (RM, register 117)
   Who_Am_I_Value : constant Byte := 16#68#;

   --  PWR_MGMT_1 (RM, register 107): DEVICE_RESET[7], SLEEP[6],
   --  CLKSEL[2:0]. CLKSEL 1 is the PLL on the X gyroscope, which RM
   --  recommends over the internal 8 MHz oscillator.
   Device_Reset_Bit : constant Byte := 2#1000_0000#;
   Sleep_Bit : constant Byte := 2#0100_0000#;
   Clock_PLL_X_Gyro : constant Byte := 1;

   function Pwr_Mgmt_1 (Asleep : Boolean) return Byte is
     ((if Asleep then Sleep_Bit else 0) + Clock_PLL_X_Gyro);

   --  AccelerometerRange: AFS_SEL[4:3] is its position (RM, register
   --  28; PS, accelerometer specifications)
   type Accelerometer_Range is (Range_2G, Range_4G, Range_8G, Range_16G);

   --  GyroscopeRange: FS_SEL[4:3] is its position (RM, register 27;
   --  PS, gyroscope specifications)
   type Gyroscope_Range is
     (Range_250_Dps, Range_500_Dps, Range_1000_Dps, Range_2000_Dps);

   function Accel_Config (R : Accelerometer_Range) return Byte is
     (Byte (Accelerometer_Range'Pos (R)) * 8);
   function Gyro_Config (R : Gyroscope_Range) return Byte is
     (Byte (Gyroscope_Range'Pos (R)) * 8);

   --  DLPF_CFG[2:0] is its position (RM, register 26). One filter
   --  serves both sensors on this part; the name is the
   --  accelerometer's bandwidth (the gyroscope's is 256, 188, 98, 42,
   --  20, 10 and 5 Hz).
   type Low_Pass_Filter is
     (Hz_260, Hz_184, Hz_94, Hz_44, Hz_21, Hz_10, Hz_5);

   function Config (F : Low_Pass_Filter) return Byte is
     (Byte (Low_Pass_Filter'Pos (F)));

   --  SampleRateDivider: Sample Rate = Gyroscope Output Rate /
   --  (1 + SMPLRT_DIV), the output rate 8 kHz with the filter off
   --  (DLPF_CFG 0) and 1 kHz otherwise (RM, register 25)
   function Sample_Rate_Hz (F : Low_Pass_Filter; Divider : Byte)
     return Positive
   is ((if F = Hz_260 then 8_000 else 1_000) / (1 + Natural (Divider)))
     with Post => Sample_Rate_Hz'Result in 3 .. 8_000;

   --  DisableModes: the axes held in standby, PWR_MGMT_2's
   --  STBY_XA .. STBY_ZG, bits 5 to 0 (RM, register 108)
   type Standby_Axes is record
      Accel_X, Accel_Y, Accel_Z : Boolean := False;
      Gyro_X, Gyro_Y, Gyro_Z : Boolean := False;
   end record;

   function Bit (B : Boolean; Weight : Byte) return Byte is
     (if B then Weight else 0)
     with Pre => Weight <= 32;

   function Pwr_Mgmt_2 (A : Standby_Axes) return Byte is
     (Bit (A.Accel_X, 32) + Bit (A.Accel_Y, 16) + Bit (A.Accel_Z, 8)
      + Bit (A.Gyro_X, 4) + Bit (A.Gyro_Y, 2) + Bit (A.Gyro_Z, 1));

   ------------------------------------------------------------------
   --  Decoding. Each value is a 16-bit two's complement number, high
   --  byte first (RM, registers 59 to 72).
   ------------------------------------------------------------------
   subtype Raw_16 is Integer range -32_768 .. 32_767;

   function To_Raw_16 (High, Low : Byte) return Raw_16 is
     (if High >= 128
      then Integer (High) * 256 + Integer (Low) - 65_536
      else Integer (High) * 256 + Integer (Low));

   --  Sensitivity 16384, 8192, 4096 and 2048 LSB/g (PS). A reading
   --  in milli-g, rounded towards zero.
   subtype Milli_G is Integer range -16_000 .. 16_000;
   function To_Milli_G (Raw : Raw_16; R : Accelerometer_Range)
     return Milli_G
   is (Raw * 1_000 * 2 ** Accelerometer_Range'Pos (R) / 16_384);

   --  Sensitivity 131, 65.5, 32.8 and 16.4 LSB/(deg/s) (PS), here in
   --  tenths. A reading in milli-degrees a second, rounded towards
   --  zero.
   function Sensitivity_Tenths (R : Gyroscope_Range) return Positive is
     (case R is
        when Range_250_Dps => 1_310,
        when Range_500_Dps => 655,
        when Range_1000_Dps => 328,
        when Range_2000_Dps => 164);

   subtype Milli_Dps is Integer range -2_000_000 .. 2_000_000;
   function To_Milli_Dps (Raw : Raw_16; R : Gyroscope_Range)
     return Milli_Dps
   is (Raw * 10_000 / Sensitivity_Tenths (R));

   --  Temperature in degrees C = TEMP_OUT / 340 + 36.53 (RM,
   --  registers 65 and 66), here in hundredths, rounded towards zero
   --  before the offset
   subtype Centi_Celsius is Integer range -6_000 .. 13_300;
   function To_Centi_Celsius (Raw : Raw_16) return Centi_Celsius is
     (Raw * 100 / 340 + 3_653);

   --  A raw reading less its bias, kept in range
   function Less_Bias (Raw : Raw_16; Bias : Raw_16) return Raw_16 is
     (Integer'Max (-32_768, Integer'Min (32_767, Raw - Bias)));

   --  Three axes
   type Vector is record
      X, Y, Z : Integer := 0;
   end record;

   --  The burst from ACCEL_XOUT_H (0x3B) to GYRO_ZOUT_L (0x48):
   --  accelerometer X, Y, Z, temperature, gyroscope X, Y, Z
   type Burst is array (0 .. 13) of Byte;

   function Raw_At (B : Burst; Word : Natural) return Raw_16 is
     (To_Raw_16 (B (2 * Word), B (2 * Word + 1)))
     with Pre => Word <= 6;

   function In_Raw (V : Vector) return Boolean is
     (V.X in Raw_16 and then V.Y in Raw_16 and then V.Z in Raw_16);

   --  A reading in Keel's units
   type Reading is record
      Acceleration : Vector;       --  milli-g
      Rotation : Vector;           --  milli-degrees a second
      Temperature : Integer := 0;  --  hundredths of a degree C
   end record;

   function Decode
     (B : Burst; A : Accelerometer_Range; G : Gyroscope_Range;
      Gyro_Bias : Vector) return Reading
     with Pre => In_Raw (Gyro_Bias),
          Post => Decode'Result.Acceleration.X in Milli_G
                  and then Decode'Result.Acceleration.Y in Milli_G
                  and then Decode'Result.Acceleration.Z in Milli_G
                  and then Decode'Result.Rotation.X in Milli_Dps
                  and then Decode'Result.Rotation.Y in Milli_Dps
                  and then Decode'Result.Rotation.Z in Milli_Dps
                  and then Decode'Result.Temperature in Centi_Celsius;
end Keel.Device.MPU6050;
