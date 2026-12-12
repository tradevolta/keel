--  SPDX-License-Identifier: Apache-2.0
--  Tester: the test rig's second Pico. keelsh, with commands that
--  measure the board under test and drive its inputs; the rig's
--  runner sends them and reads the one-line answers.
with Board;
with Commands;
with Console_Log;   use Console_Log;
with Console_Shell;
with Keel;          use Keel;
with Probes;
with Tester_Commands;

procedure Tester is
   Stat : Status;
begin
   Board.Initialize;
   Commands.Register_All;
   Tester_Commands.Register;
   Probes.Open (Stat);
   Console_Shell.Start ("tester, keel " & Keel.Version & " on "
                        & Board.Name);
   if Stat /= Ok then
      Log.Error ("probes: " & Stat'Image);
   end if;
   loop
      Console_Shell.Poll;
      Board.Idle;
   end loop;
end Tester;
