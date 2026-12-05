--  SPDX-License-Identifier: Apache-2.0
--  Motor_IO on the host: the bridge's pins land in variables, the
--  encoder is the model's, and the cycle counter counts the
--  monotonic clock's nanoseconds. The model moves when the test
--  says, with the duty the bridge last set.
with Ada.Real_Time; use Ada.Real_Time;
with Keel.Drivers.TB6612.Bridge;
with Keel.GPIO; use Keel.GPIO;
with Rig;

package body Motor_IO is
   use Keel.Drivers.TB6612;

   Full_Level : constant := 7_500;

   procedure Set_IN1 (To : Level) is
   begin
      Rig.Pin_State.IN1 := To;
   end Set_IN1;

   procedure Set_IN2 (To : Level) is
   begin
      Rig.Pin_State.IN2 := To;
   end Set_IN2;

   procedure Set_STBY (To : Level) is
   begin
      Rig.Pin_State.STBY := To;
   end Set_STBY;

   procedure Set_PWM (Duty : Natural) is
   begin
      Rig.PWM_Level := Duty;
   end Set_PWM;

   package Bridge is new Keel.Drivers.TB6612.Bridge
     (Set_IN1, Set_IN2, Set_STBY, Set_PWM,
      Full => Full_Level, Max_Step => Full_Level / 10);

   function Full return Full_Scale is (Full_Level);

   procedure Initialize (Stat : out Keel.Status) is
   begin
      Bridge.Initialize;
      Stat := Keel.Ok;
   end Initialize;

   Epoch : constant Time := Clock;

   procedure Start_Cycle_Counter is null;

   function Cycles return Interfaces.Unsigned_32 is
     (Interfaces.Unsigned_32
        (Long_Long_Integer (To_Duration (Clock - Epoch) * 1.0E9)
         mod 2**32));

   procedure Read_Count
     (Value : out Keel.Encoder.Count; Stat : out Keel.Status) is
   begin
      Value := Rig.Encoder_Count;
      Stat := (if Rig.Encoder_Works then Keel.Ok else Keel.Timeout);
   end Read_Count;

   procedure Arm (Want : Command; Done : out Boolean) is
   begin
      Bridge.Arm (Want, Done);
   end Arm;

   procedure Disarm is
   begin
      Bridge.Disarm;
   end Disarm;

   procedure Drive (Want : Command) is
   begin
      Bridge.Drive (Want);
   end Drive;

   function Is_Armed return Boolean is (Bridge.Is_Armed);
   function Applied return Command is (Bridge.Applied);

   procedure Probe (High : Boolean) is
   begin
      Rig.Probe_High := High;
   end Probe;

   function Name return String is ("host model");
end Motor_IO;
