--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.PWM.Bus_Adapter
  with SPARK_Mode => Off
is
   use type Keel.Units.Hertz;

   overriding procedure Set_Level
     (P : in out Device;
      Level : Keel.PWM.Count;
      Stat : out Keel.Device.Status)
   is
      Full : constant Level_Range := P.Full;
   begin
      if not P.Opened then
         Stat := Not_Open;
         return;
      end if;
      P.Level := (if Natural (Level) > Full then Keel.PWM.Count (Full) else Level);
      Set_Level (P.Port.all, P.Level);
      P.Config.Duty_Cycle :=
        Keel.PWM.Duty (Long_Float (P.Level) / Long_Float (Full));
      Stat := Ok;
   end Set_Level;

   overriding procedure Set_Duty_Cycle
     (P : in out Device;
      Duty_Cycle : Keel.PWM.Duty;
      Stat : out Keel.Device.Status) is
   begin
      if not P.Opened then
         Stat := Not_Open;
         return;
      end if;
      Set_Level
        (P, Keel.PWM.Level_For (Setting_Of (P.Port.all), Duty_Cycle),
         Stat);
      if Stat = Ok then
         P.Config.Duty_Cycle := Duty_Cycle;
      end if;
   end Set_Duty_Cycle;

   procedure Open
     (P : in out Device; Want : Settings; Stat : out Keel.Device.Status)
   is
      S : constant Keel.PWM.Setting := Setting_Of (P.Port.all);
   begin
      if P.Opened then
         Stat := In_Use;
         return;
      end if;
      P.Full := Keel.PWM.Top (S) + 1;
      P.Config := Want;
      P.Config.Frequency := Keel.PWM.Output (S);
      P.Opened := True;
      Set_Duty_Cycle (P, Want.Duty_Cycle, Stat);
   end Open;

   procedure Close (P : in out Device) is
   begin
      if P.Opened then
         Set_Level (P.Port.all, 0);
      end if;
      P.Level := 0;
      P.Config.Duty_Cycle := 0.0;
      P.Opened := False;
   end Close;

   procedure Set_Frequency
     (P : in out Device;
      Frequency : Keel.Units.Hertz;
      Stat : out Keel.Device.Status) is
   begin
      if not P.Opened then
         Stat := Not_Open;
      elsif Frequency = P.Config.Frequency then
         Stat := Ok;
      else
         Stat := Not_Supported;
      end if;
   end Set_Frequency;
end Keel.Device.PWM.Bus_Adapter;
