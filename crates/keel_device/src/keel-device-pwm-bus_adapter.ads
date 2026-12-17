--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.PWM.Bus_Adapter (experimental): a PWM_Handle on any
--  claimed PWM output with Set_Level and Setting_Of, such as
--  Keel.PWM.RP2350.Output or Keel.PWM.STM32G4.Output. The output is
--  claimed beforehand with its Keel.PWM.Setting; Open records that
--  setting and applies the wanted duty cycle.
with Keel.PWM;

generic
   type Output (<>) is limited private;
   with procedure Set_Level
     (O : in out Output; Level : Keel.PWM.Count);
   with function Setting_Of (O : Output) return Keel.PWM.Setting;
package Keel.Device.PWM.Bus_Adapter
  with SPARK_Mode => Off
is
   type Device (Port : not null access Output) is
     new PWM_Handle with private;

   --  In_Use: already open
   procedure Open
     (P : in out Device; Want : Settings; Stat : out Keel.Device.Status);
   --  Duty 0, then closed
   procedure Close (P : in out Device);

   overriding procedure Set_Duty_Cycle
     (P : in out Device;
      Duty_Cycle : Keel.PWM.Duty;
      Stat : out Keel.Device.Status);
   overriding procedure Set_Level
     (P : in out Device;
      Level : Keel.PWM.Count;
      Stat : out Keel.Device.Status);

   --  Not_Supported: Want isn't the frequency the output was
   --  claimed with
   procedure Set_Frequency
     (P : in out Device;
      Frequency : Keel.Units.Hertz;
      Stat : out Keel.Device.Status);
private
   type Device (Port : not null access Output) is
     new PWM_Handle with null record;
end Keel.Device.PWM.Bus_Adapter;
