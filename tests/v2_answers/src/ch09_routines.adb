--  SPDX-License-Identifier: Apache-2.0
--  Run Chapter 9's answer routines; exit 1 if any failed
with Ada.Command_Line;
with AUnit; use AUnit;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Suites; use AUnit.Test_Suites;
with Answer_Tests;

procedure Ch09_Routines is
   function Suite return Access_Test_Suite is
      S : constant Access_Test_Suite := new Test_Suite;
   begin
      S.Add_Test (new Answer_Tests.Case_Type);
      return S;
   end Suite;

   function Run is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Run (Reporter) /= Success then
      Ada.Command_Line.Set_Exit_Status (1);
   end if;
end Ch09_Routines;
