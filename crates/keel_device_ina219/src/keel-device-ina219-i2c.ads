--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.INA219.I2C (experimental): an INA219 on any
--  Keel.Device.I2C_Bus device, after nanoFramework's Ina219. The
--  register reads and writes, calibration and conversions are
--  Keel.Drivers.INA219's (the book's Chapter 14 driver), instantiated
--  over the handle.
--
--  Current and power need a calibration first (Set_Calibration);
--  until then Read_Current and Read_Power say Invalid_Config.
with Keel.Device.I2C_Bus;

package Keel.Device.INA219.I2C
  with SPARK_Mode => Off
is
   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Write Want to the configuration register. Not_Open: the handle
   --  isn't open. Io_Error: the bus failed.
   procedure Open
     (S : in out Sensor; Want : Settings := (others => <>);
      Stat : out Status);
   function Is_Open (S : Sensor) return Boolean;

   procedure Set_Settings
     (S : in out Sensor; Want : Settings; Stat : out Status);
   function Settings_Of (S : Sensor) return Settings;

   --  SetCalibration: the current register's step and the shunt
   procedure Set_Calibration
     (S : in out Sensor; Current_LSB : Current_LSB_Microamps;
      Shunt : Shunt_Milliohms; Stat : out Status);
   function Is_Calibrated (S : Sensor) return Boolean;
   function Calibration_Of (S : Sensor) return Word;

   --  ReadBusVoltage (mV), ReadShuntVoltage (uV), ReadCurrent (uA),
   --  ReadPower (uW)
   procedure Read_Bus_Voltage
     (S : in out Sensor; Millivolts : out Natural; Stat : out Status);
   procedure Read_Shunt_Voltage
     (S : in out Sensor; Microvolts : out Integer; Stat : out Status);
   procedure Read_Current
     (S : in out Sensor; Microamps : out Integer; Stat : out Status);
   procedure Read_Power
     (S : in out Sensor; Microwatts : out Natural; Stat : out Status);

   --  Reset: RST, then the defaults; the calibration is lost
   procedure Reset (S : in out Sensor; Stat : out Status);

private
   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
      Current : Settings;
      LSB : Current_LSB_Microamps := 1;
      Calibration : Word := 0;
   end record;
end Keel.Device.INA219.I2C;
