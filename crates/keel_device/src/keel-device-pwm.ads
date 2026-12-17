--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.PWM (experimental): one PWM output as a device
--  handle, after nanoFramework's System.Device.Pwm. Settings is
--  PwmChannel's frequency and duty cycle; PWM_Handle is the
--  channel: Open (Start), Close (Stop), Set_Duty_Cycle
--  (DutyCycle) and Set_Frequency (Frequency), with Duty_Cycle_Of
--  and Frequency_Of. The generic child Bus_Adapter makes one from
--  any claimed Keel.PWM output (Keel.PWM.RP2350.Output,
--  Keel.PWM.STM32G4.Output).
--
--  Keel's PWM outputs are set up with a Keel.PWM.Setting when they
--  are claimed, which fixes the frequency; the handle records it,
--  and Set_Frequency can only ask for the frequency it has.
with Keel.PWM;
with Keel.Units;

package Keel.Device.PWM
  with SPARK_Mode => Off
is
   type Settings is record
      Frequency : Keel.Units.Hertz := 1_000.0;
      --  0.0 .. 1.0
      Duty_Cycle : Keel.PWM.Duty := 0.0;
   end record;

   type PWM_Handle is abstract tagged limited private;

   --  Set the duty cycle, 0.0 (always low) to 1.0 (always high)
   procedure Set_Duty_Cycle
     (P : in out PWM_Handle;
      Duty_Cycle : Keel.PWM.Duty;
      Stat : out Keel.Device.Status) is abstract;

   --  The output's PWM level: Level counts of each period high
   procedure Set_Level
     (P : in out PWM_Handle;
      Level : Keel.PWM.Count;
      Stat : out Keel.Device.Status) is abstract;

   function Settings_Of (P : PWM_Handle'Class) return Settings;
   function Duty_Cycle_Of (P : PWM_Handle'Class) return Keel.PWM.Duty;
   function Frequency_Of (P : PWM_Handle'Class) return Keel.Units.Hertz;
   function Level_Of (P : PWM_Handle'Class) return Keel.PWM.Count;
   --  The level that keeps the output high all the time
   subtype Level_Range is Natural range 0 .. 2**16;
   function Full_Level_Of (P : PWM_Handle'Class) return Level_Range;
   function Is_Open (P : PWM_Handle'Class) return Boolean;

private
   type PWM_Handle is abstract tagged limited record
      Config : Settings;
      Level : Keel.PWM.Count := 0;
      Full : Level_Range := 1;
      Opened : Boolean := False;
   end record;
end Keel.Device.PWM;
