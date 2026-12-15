--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.SHT4x.I2C (experimental): an SHT4x on any
--  Keel.Device.I2C_Bus device, after nanoFramework's
--  Iot.Device.Sht4x (its ReadData in high precision, without the
--  heater). Everything that talks to the chip is Keel.Drivers.SHT4x,
--  run on the handle through Keel.Device.I2C_Bus.Controller_View.
--
--  The sensor doesn't stretch the clock and refuses its address
--  while it measures, so a measurement is two calls with the waiting
--  between them, the caller's: Start_Measurement, wait
--  Measurement_Time, Read_Measurement. Read_Measurement says
--  Not_Ready while the sensor still refuses.
with Interfaces;
with Keel.Drivers;
with Keel.Device.I2C_Bus;
private with Keel.Drivers.SHT4x;
private with Keel.Device.I2C_Bus.Controller_View;

package Keel.Device.SHT4x.I2C
  with SPARK_Mode => Off
is
   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Read the serial number: the chip is there and its CRC checks.
   --  Not_Open: the handle isn't open. Io_Error: the bus failed or
   --  a CRC didn't match (Last_Error says which).
   procedure Open (S : in out Sensor; Stat : out Status);
   function Is_Open (S : Sensor) return Boolean;
   function Serial_Number_Of (S : Sensor) return Interfaces.Unsigned_32;

   --  Send the high-repeatability measure command (0xFD)
   procedure Start_Measurement (S : in out Sensor; Stat : out Status);
   function Is_Measuring (S : Sensor) return Boolean;

   --  The result. Not_Ready: still measuring, or none was started.
   procedure Read_Measurement
     (S : in out Sensor; Result : out Reading; Stat : out Status);

   --  The soft reset (0x94); wait Reset_Time, then Open again
   procedure Reset (S : in out Sensor; Stat : out Status);

   --  The driver's own result behind the last Io_Error or Not_Ready
   function Last_Error (S : Sensor) return Keel.Drivers.Reading_Status;

private
   package Driver is new Keel.Drivers.SHT4x
     (Keel.Device.I2C_Bus.Controller_View.Signature);

   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
      Dev : Driver.Device;
      Serial : Interfaces.Unsigned_32 := 0;
      Last : Keel.Drivers.Reading_Status := Keel.Drivers.Ok;
   end record;
end Keel.Device.SHT4x.I2C;
