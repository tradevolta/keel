--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.TB6612.Bridge is
   State : Channel := Disarmed;
   Now : Mode := Standby;

   --  Into standby, STBY goes low first; out of it, last, once
   --  IN1, IN2 and PWM say what to do. The chip's own dead time
   --  covers the change between modes (datasheet, "H-SW Operating
   --  Description").
   procedure Apply (M : Mode; Duty : Natural) is
      P : constant Pins := Pins_For (M);
   begin
      if M = Standby then
         Set_STBY (Low);
      end if;
      Set_PWM (Duty);
      Set_IN1 (P.IN1);
      Set_IN2 (P.IN2);
      Set_STBY (P.STBY);
      Now := M;
   end Apply;

   procedure Initialize is
   begin
      State := Disarmed;
      Apply (Standby, 0);
   end Initialize;

   procedure Arm (Want : Command; Done : out Boolean) is
   begin
      Arm (State, Want, Done);
   end Arm;

   procedure Disarm is
   begin
      Disarm (State);
      Apply (Standby, 0);
   end Disarm;

   procedure Drive (Want : Command) is
      M : Mode;
      Duty : Natural;
   begin
      Decide (State, Want, Full, Max_Step, M, Duty);
      Apply (M, Duty);
   end Drive;

   function Is_Armed return Boolean is (Armed (State));
   function Applied return Command is (Applied (State));
   function Mode_Now return Mode is (Now);
end Keel.Drivers.TB6612.Bridge;
