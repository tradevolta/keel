--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Bmxx80.Bme280 (experimental): the BME280 on any
--  Keel.Device.I2c device, after nanoFramework's
--  Iot.Device.Bmxx80.Bme280. Open checks the chip id and reads the
--  part's calibration; the sampling, filter and standby settings are
--  kept and written by the next Set_Power_Mode; Read reads all three
--  values in one burst and compensates them with the datasheet's
--  integer formulas (BST-BME280-DS001-24, 4.2.3), the proved ones of
--  Keel.Drivers.BME280.
--
--  A forced measurement: Set_Power_Mode (Forced), wait
--  Get_Measurement_Duration, Read. A value whose sampling is Skipped
--  comes back not valid; with temperature skipped, none is.
with Keel.Device.I2c;
private with Keel.Drivers.BME280;

package Keel.Device.Bmxx80.Bme280
  with SPARK_Mode => Off
is
   type Sensor
     (Device : not null access Keel.Device.I2c.I2c_Device'Class)
   is limited private;

   --  Not_Supported: the id register isn't 0x60. Io_Error: the bus
   --  failed (the device's Last_Bus_Status says how). Ok leaves the
   --  sensor asleep with the settings written.
   procedure Open (S : in out Sensor; Stat : out Status);
   function Is_Open (S : Sensor) return Boolean;

   procedure Set_Temperature_Sampling (S : in out Sensor; V : Sampling);
   procedure Set_Pressure_Sampling (S : in out Sensor; V : Sampling);
   procedure Set_Humidity_Sampling (S : in out Sensor; V : Sampling);
   procedure Set_Filter_Mode (S : in out Sensor; V : Filtering_Mode);
   procedure Set_Standby_Time (S : in out Sensor; V : Standby_Time);

   function Temperature_Sampling (S : Sensor) return Sampling;
   function Pressure_Sampling (S : Sensor) return Sampling;
   function Humidity_Sampling (S : Sensor) return Sampling;

   --  Write ctrl_hum, config and ctrl_meas: the settings, then Mode
   procedure Set_Power_Mode
     (S : in out Sensor; Mode : Power_Mode; Stat : out Status);

   --  GetMeasurementDuration for the current sampling
   function Get_Measurement_Duration
     (S : Sensor) return Keel.Time.Time_Span;

   --  The status register's measuring bit
   procedure Read_Status
     (S : in out Sensor; Measuring : out Boolean; Stat : out Status);

   procedure Read
     (S : in out Sensor; Result : out Read_Result; Stat : out Status);

   --  The soft reset (5.4.2); Open again afterwards
   procedure Reset (S : in out Sensor; Stat : out Status);

private
   type Sensor
     (Device : not null access Keel.Device.I2c.I2c_Device'Class)
   is limited record
      Opened : Boolean := False;
      Cal : Keel.Drivers.BME280.Calibration;
      T_S : Sampling := Ultra_Low_Power;
      P_S : Sampling := Ultra_Low_Power;
      H_S : Sampling := Ultra_Low_Power;
      Filter : Filtering_Mode := Off;
      Standby : Standby_Time := Ms0_5;
   end record;
end Keel.Device.Bmxx80.Bme280;
