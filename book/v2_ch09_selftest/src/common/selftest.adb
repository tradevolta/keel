--  SPDX-License-Identifier: Apache-2.0
--  Self-test: keelsh with two more commands, selftest, which prints
--  the board's own checks as TAP, and crash, which shows the crash
--  dumps kept in flash and can cause one on purpose.
with Board;
with Commands;
with Console_Log;   use Console_Log;
with Console_Shell;
with Crash_Store;
with Keel;
with Keel.Startup;
with Test_Commands;

procedure Selftest is
   Armed : Boolean;
begin
   Board.Initialize;
   Commands.Register_All;
   Test_Commands.Register;
   Console_Shell.Start ("self-test, keel " & Keel.Version & " on "
                        & Board.Name);
   Crash_Store.Arm (Armed);
   if not Armed then
      Log.Error ("crash log: flash region unusable");
   end if;
   Keel.Startup.Breadcrumb := 1;
   loop
      Console_Shell.Poll;
      Board.Idle;
   end loop;
end Selftest;
