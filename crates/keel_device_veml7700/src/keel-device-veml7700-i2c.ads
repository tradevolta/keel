--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.VEML7700.I2C (experimental): a VEML7700 on any
--  Keel.Device.I2C_Bus device. Everything that talks to the chip is
--  Keel.Drivers.VEML7700.I2C, run on the handle through
--  Keel.Device.I2C_Bus.Controller_View.
--
--  A reading may take several integrations, each at a new setting,
--  as application note 84323's flow chart does: call Read_Step;
--  while Done is False, wait Wait_Time and call it again (at most
--  Keel.Drivers.VEML7700.I2C's Max_Steps times).
with Keel.Drivers;
with Keel.Device.I2C_Bus;
with Keel.Time;
private with Keel.Drivers.VEML7700.I2C;
private with Keel.Device.I2C_Bus.Controller_View;

package Keel.Device.VEML7700.I2C
  with SPARK_Mode => Off
is
   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Check the id (0x81) and power on at the first setting.
   --  Not_Supported: another chip. Io_Error: the bus failed.
   procedure Open (S : in out Sensor; Stat : out Status);
   function Is_Open (S : Sensor) return Boolean;

   procedure Read_Step
     (S : in out Sensor; Result : out Reading; Done : out Boolean;
      Stat : out Status);

   --  The wait before the next Read_Step: the integration time and
   --  2.5 ms
   function Wait_Time (S : Sensor) return Keel.Time.Time_Span;
   function Setting_Of (S : Sensor) return Setting;

   function Last_Error (S : Sensor) return Keel.Drivers.Reading_Status;

private
   package Driver is new Keel.Drivers.VEML7700.I2C
     (Keel.Device.I2C_Bus.Controller_View.Signature);

   type Sensor
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
      Dev : Driver.Device;
      Last : Keel.Drivers.Reading_Status := Keel.Drivers.Ok;
   end record;
end Keel.Device.VEML7700.I2C;
