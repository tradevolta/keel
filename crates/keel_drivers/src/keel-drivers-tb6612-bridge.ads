--  SPDX-License-Identifier: Apache-2.0
--  One TB6612 channel on a board: the board's pins and PWM output
--  as procedures, and a Channel's interlocks between them and the
--  commands. Full is the PWM's level for 100 %, Max_Step how far a
--  command may move in one call.
generic
   with procedure Set_IN1 (To : Level);
   with procedure Set_IN2 (To : Level);
   with procedure Set_STBY (To : Level);
   with procedure Set_PWM (Duty : Natural);
   Full : Full_Scale;
   Max_Step : Full_Scale;
package Keel.Drivers.TB6612.Bridge is
   --  Standby: nothing is driven until Arm
   procedure Initialize;

   procedure Arm (Want : Command; Done : out Boolean);
   --  Standby at once
   procedure Disarm;

   --  Drive toward Want, within the interlocks
   procedure Drive (Want : Command);

   function Is_Armed return Boolean;
   function Applied return Command;
   function Mode_Now return Mode;
end Keel.Drivers.TB6612.Bridge;
