--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.MPU6050.I2C (experimental): the MPU-6050 on any
--  Keel.Device.I2C_Bus device, after nanoFramework's
--  Iot.Device.Mpu6050. Open checks WHO_AM_I, wakes the part (it
--  powers up asleep) on the X gyroscope's PLL, and writes the kept
--  settings. A setter writes at once when the sensor is open and is
--  kept for Open when it is not. Read reads all seven values in one
--  14-byte burst and decodes them with the proved
--  Keel.Device.MPU6050.Decode.
--
--  Not here yet: the FIFO, wake-on-motion, the auxiliary I2C master
--  and the interrupt pin.
with Keel.Device.I2C_Bus;

package Keel.Device.MPU6050.I2C
  with SPARK_Mode => Off
is
   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Not_Supported: WHO_AM_I isn't 0x68. Io_Error: the bus failed
   --  (the device's Last_Bus_Status says how).
   procedure Open (S : in out Sensor; Stat : out Status);
   function Is_Open (S : Sensor) return Boolean;

   procedure Set_Accelerometer_Range
     (S : in out Sensor; V : Accelerometer_Range; Stat : out Status);
   procedure Set_Gyroscope_Range
     (S : in out Sensor; V : Gyroscope_Range; Stat : out Status);
   procedure Set_Low_Pass_Filter
     (S : in out Sensor; V : Low_Pass_Filter; Stat : out Status);
   procedure Set_Sample_Rate_Divider
     (S : in out Sensor; V : Byte; Stat : out Status);
   procedure Set_Standby
     (S : in out Sensor; V : Standby_Axes; Stat : out Status);

   function Accelerometer_Range_Of
     (S : Sensor) return Accelerometer_Range;
   function Gyroscope_Range_Of (S : Sensor) return Gyroscope_Range;
   function Low_Pass_Filter_Of (S : Sensor) return Low_Pass_Filter;
   function Sample_Rate_Divider_Of (S : Sensor) return Byte;
   function Standby_Of (S : Sensor) return Standby_Axes;
   function Sample_Rate_Hz (S : Sensor) return Positive;

   --  SLEEP on and off
   procedure Sleep (S : in out Sensor; Stat : out Status);
   procedure Wake (S : in out Sensor; Stat : out Status);

   --  DEVICE_RESET. Wait Reset_Time (microseconds; Keel's choice,
   --  generous) and Open again.
   Reset_Time : constant := 100_000;
   procedure Reset (S : in out Sensor; Stat : out Status);

   --  The whole burst in Keel's units, the gyroscope less its bias
   procedure Read
     (S : in out Sensor; Result : out Reading; Stat : out Status);
   --  GetAccelerometer (milli-g), GetGyroscopeReading (milli-dps),
   --  GetTemperature (hundredths of a degree C)
   procedure Read_Acceleration
     (S : in out Sensor; Value : out Vector; Stat : out Status);
   procedure Read_Rotation
     (S : in out Sensor; Value : out Vector; Stat : out Status);
   procedure Read_Temperature
     (S : in out Sensor; Value : out Integer; Stat : out Status);

   --  CalibrateGyroscopeAccelerometer, the gyroscope half: average
   --  Samples raw readings with the part held still, and subtract
   --  that bias from every later reading. They are read back to
   --  back, so at a low sample rate several are the same sample.
   procedure Calibrate_Gyroscope
     (S : in out Sensor; Samples : Positive; Stat : out Status)
     with Pre => Samples <= 1_000;
   --  The bias, in raw counts
   function Gyroscope_Bias (S : Sensor) return Vector;

private
   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
      Accel : Accelerometer_Range := Range_2G;
      Gyro : Gyroscope_Range := Range_250_Dps;
      Filter : Low_Pass_Filter := Hz_44;
      Divider : Byte := 9;   --  100 Hz with the filter on
      Standby : Standby_Axes;
      Bias : Vector;
   end record;
end Keel.Device.MPU6050.I2C;
