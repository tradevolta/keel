--  SPDX-License-Identifier: Apache-2.0
with Console_Shell;  use Console_Shell;
with Crash_Store;
with Interfaces;     use Interfaces;
with Keel;
with Keel.CLI.Words; use Keel.CLI.Words;
with Keel.FS;
with Keel.Startup;
with Self_Checks;
with System;

package body Test_Commands is
   use type Keel.Status;

   --  selftest
   procedure Selftest (Args : Arguments) is
      pragma Unreferenced (Args);
   begin
      Self_Checks.Run;
   end Selftest;

   --  A word in no memory: reading it is a bus fault, which becomes
   --  a HardFault, since Keel leaves BusFault disabled
   Nowhere : Unsigned_32
     with Import, Volatile,
          Address => System'To_Address (16#F000_0000#);

   --  crash [clear|test N]
   procedure Crash (Args : Arguments) is
      R : Keel.FS.Result;
      N : Number;
      OK : Boolean;
   begin
      if Count (Args) = 1 then
         Crash_Store.Show;
      elsif Count (Args) = 2 and then Word (Args, 2) = "clear" then
         Crash_Store.Log.Clear (R);
         Put_Line (R'Image);
      elsif Count (Args) = 3 and then Word (Args, 2) = "test" then
         To_Number (Word (Args, 3), N, OK);
         if not OK or else N < 0 then
            Show_Usage ("crash");
            return;
         end if;
         Keel.Startup.Breadcrumb := Unsigned_32 (N);
         Put_Line ("reading 0xF0000000");
         Put_Line (Nowhere'Image);
      else
         Show_Usage ("crash");
      end if;
   end Crash;

   procedure Register is
      procedure Add
        (Name, Usage : String; Run : not null Handler)
      is
         Stat : Keel.Status;
      begin
         Console_Shell.Register (Name, Usage, Run, Stat);
         pragma Assert (Stat = Keel.Ok);
      end Add;
   begin
      Add ("selftest", "selftest", Selftest'Access);
      Add ("crash", "crash [clear|test N]", Crash'Access);
   end Register;
end Test_Commands;
