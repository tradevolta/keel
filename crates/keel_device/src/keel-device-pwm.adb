--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.PWM
  with SPARK_Mode => Off
is
   function Settings_Of (P : PWM_Handle'Class) return Settings is
     (P.Config);
   function Duty_Cycle_Of (P : PWM_Handle'Class) return Keel.PWM.Duty is
     (P.Config.Duty_Cycle);
   function Frequency_Of (P : PWM_Handle'Class) return Keel.Units.Hertz is
     (P.Config.Frequency);
   function Level_Of (P : PWM_Handle'Class) return Keel.PWM.Count is
     (P.Level);
   function Full_Level_Of (P : PWM_Handle'Class) return Level_Range is
     (P.Full);
   function Is_Open (P : PWM_Handle'Class) return Boolean is (P.Opened);
end Keel.Device.PWM;
