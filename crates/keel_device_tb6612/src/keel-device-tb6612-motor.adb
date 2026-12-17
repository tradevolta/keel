--  SPDX-License-Identifier: Apache-2.0
with Keel.GPIO; use Keel.GPIO;
with Keel.PWM;

package body Keel.Device.TB6612.Motor
  with SPARK_Mode => Off
is
   use type Drv.Mode;
   Full_Scale : constant Drv.Full_Scale := Drv.Max_Full;
   Step : constant Drv.Full_Scale :=
     Drv.Full_Scale'Max (1, Max_Step * Drv.Max_Full / 100);

   function To_Command (S : Speed) return Drv.Command is
     (S * Drv.Max_Full / 100);

   --  Keel.Drivers.TB6612.Bridge's Apply: into standby, STBY goes
   --  low first; out of it, last, once IN1, IN2 and PWM say what to
   --  do.
   procedure Apply
     (M : in out Motor; Mo : Drv.Mode; Duty : Natural;
      Stat : out Status)
   is
      P : constant Drv.Pins := Drv.Pins_For (Mo);
      Full : constant Keel.Device.PWM.Level_Range := M.PWM.Full_Level_Of;
      Level : constant Natural :=
        Natural (Long_Long_Integer (Duty) * Long_Long_Integer (Full)
                 / Long_Long_Integer (Full_Scale));
   begin
      if Mo = Drv.Standby then
         Lines.Set (M.STBY.all, Low);
      end if;
      M.PWM.Set_Level (Keel.PWM.Count (Level), Stat);
      Lines.Set (M.IN1.all, P.IN1);
      Lines.Set (M.IN2.all, P.IN2);
      Lines.Set (M.STBY.all, P.STBY);
      M.Now_Mode := Mo;
   end Apply;

   procedure Open (M : in out Motor; Stat : out Status) is
   begin
      if not M.PWM.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      Drv.Disarm (M.State);
      Apply (M, Drv.Standby, 0, Stat);
      M.Opened := Stat = Ok;
   end Open;

   function Is_Open (M : Motor) return Boolean is (M.Opened);

   procedure Arm (M : in out Motor; Stat : out Status) is
      Done : Boolean;
   begin
      if not M.Opened then
         Stat := Not_Open;
         return;
      end if;
      Drv.Arm (M.State, 0, Done);
      Stat := (if Done then Ok else Invalid_Config);
   end Arm;

   procedure Disarm (M : in out Motor; Stat : out Status) is
   begin
      if not M.Opened then
         Stat := Not_Open;
         return;
      end if;
      Drv.Disarm (M.State);
      Apply (M, Drv.Standby, 0, Stat);
   end Disarm;

   function Is_Armed (M : Motor) return Boolean is
     (Drv.Armed (M.State));

   procedure Set_Speed
     (M : in out Motor; Want : Speed; Stat : out Status)
   is
      Mo : Drv.Mode;
      Duty : Natural;
   begin
      if not M.Opened then
         Stat := Not_Open;
         return;
      elsif not Drv.Armed (M.State) then
         Stat := Not_Supported;
         return;
      end if;
      Drv.Decide (M.State, To_Command (Want), Full_Scale, Step, Mo, Duty);
      Apply (M, Mo, Duty, Stat);
   end Set_Speed;

   function Speed_Of (M : Motor) return Speed is
     (Speed (Drv.Applied (M.State) * 100 / Drv.Max_Full));
   function Mode_Of (M : Motor) return Mode is (M.Now_Mode);
end Keel.Device.TB6612.Motor;
