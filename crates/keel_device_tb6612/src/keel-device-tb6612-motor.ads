--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.TB6612.Motor (experimental): one TB6612 channel,
--  after nanoFramework's DCMotor (SetSpeed): IN1, IN2 and STBY as
--  Keel.GPIO.Lines outputs, and the PWM input as a Keel.Device.PWM
--  handle. What the pins do is Keel.Drivers.TB6612's: its Channel
--  interlocks (a channel drives nothing until it is armed, arming
--  needs speed 0, and a speed moves at most Max_Step percent a
--  call), Decide, and Pins_For, the datasheet's table.
with Keel.GPIO.Lines;
with Keel.Device.PWM;
private with Keel.Drivers.TB6612;

generic
   --  The most a speed may change in one Set_Speed, in percent
   Max_Step : Speed := 100;
package Keel.Device.TB6612.Motor
  with SPARK_Mode => Off
is
   package Lines renames Keel.GPIO.Lines;

   type Motor
     (IN1  : not null access Lines.Output_Line'Class;
      IN2  : not null access Lines.Output_Line'Class;
      STBY : not null access Lines.Output_Line'Class;
      PWM  : not null access Keel.Device.PWM.PWM_Handle'Class)
   is limited private;

   --  Standby, speed 0. Not_Open: the PWM handle isn't open.
   procedure Open (M : in out Motor; Stat : out Status);
   function Is_Open (M : Motor) return Boolean;

   --  Arm with speed 0. Invalid_Config: the speed isn't 0.
   procedure Arm (M : in out Motor; Stat : out Status);
   --  Standby at once
   procedure Disarm (M : in out Motor; Stat : out Status);
   function Is_Armed (M : Motor) return Boolean;

   --  Drive toward Want, within Max_Step a call. Not_Supported:
   --  not armed (nothing changes).
   procedure Set_Speed
     (M : in out Motor; Want : Speed; Stat : out Status);
   --  The speed applied now, in percent
   function Speed_Of (M : Motor) return Speed;
   function Mode_Of (M : Motor) return Mode;

private
   package Drv renames Keel.Drivers.TB6612;

   type Motor
     (IN1  : not null access Lines.Output_Line'Class;
      IN2  : not null access Lines.Output_Line'Class;
      STBY : not null access Lines.Output_Line'Class;
      PWM  : not null access Keel.Device.PWM.PWM_Handle'Class)
   is limited record
      Opened : Boolean := False;
      State : Drv.Channel := Drv.Disarmed;
      Now_Mode : Drv.Mode := Drv.Standby;
   end record;
end Keel.Device.TB6612.Motor;
