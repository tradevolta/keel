--  SPDX-License-Identifier: Apache-2.0
with Commands;       use Commands;
with Console_Shell;  use Console_Shell;
with Keel;
with Keel.CLI.Words; use Keel.CLI.Words;
with Probes;

package body Tester_Commands is
   use type Keel.Status;

   --  Argument N as a number in First .. Last
   procedure Arg
     (Args : Arguments; N : Positive; First, Last : Integer;
      V : out Integer; OK : out Boolean)
   is
      X : Number;
   begin
      V := First;
      OK := Count (Args) >= N;
      if OK then
         To_Number (Word (Args, N), X, OK);
         OK := OK and then X in First .. Last;
         if OK then
            V := X;
         end if;
      end if;
   end Arg;

   procedure Bad is
   begin
      Put_Line ("err usage");
   end Bad;

   --  ping
   procedure Ping (Args : Arguments) is
      pragma Unreferenced (Args);
   begin
      Put_Line ("ok");
   end Ping;

   --  count MS: rising edges on GP2
   procedure Count_Edges (Args : Arguments) is
      Ms : Integer;
      OK : Boolean;
   begin
      Arg (Args, 2, 1, 10_000, Ms, OK);
      if OK then
         Put_Line ("ok " & Image (Probes.Count (Ms)));
      else
         Bad;
      end if;
   end Count_Edges;

   --  width MS: GP3's next high pulse, in microseconds
   procedure Width (Args : Arguments) is
      Ms, Us : Integer;
      OK, Found : Boolean;
   begin
      Arg (Args, 2, 1, 10_000, Ms, OK);
      if not OK then
         Bad;
         return;
      end if;
      Probes.Width (Ms, Us, Found);
      if Found then
         Put_Line ("ok " & Image (Us));
      else
         Put_Line ("err timeout");
      end if;
   end Width;

   --  level PIN: GP2 or GP3
   procedure Level (Args : Arguments) is
      P : Integer;
      OK : Boolean;
   begin
      Arg (Args, 2, 2, 3, P, OK);
      if OK then
         Put_Line (if Probes.Level (P) then "ok 1" else "ok 0");
      else
         Bad;
      end if;
   end Level;

   --  drive 0|1: GP4
   procedure Drive (Args : Arguments) is
      V : Integer;
      OK : Boolean;
   begin
      Arg (Args, 2, 0, 1, V, OK);
      if OK then
         Probes.Drive (V = 1);
         Put_Line ("ok");
      else
         Bad;
      end if;
   end Drive;

   --  pulse US: a high pulse on GP5
   procedure Pulse (Args : Arguments) is
      Us : Integer;
      OK : Boolean;
   begin
      Arg (Args, 2, 1, 1_000_000, Us, OK);
      if OK then
         Probes.Pulse (Us);
         Put_Line ("ok");
      else
         Bad;
      end if;
   end Pulse;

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
      Add ("ping", "ping", Ping'Access);
      Add ("count", "count MS (edges on GP2)", Count_Edges'Access);
      Add ("width", "width MS (pulse on GP3, us)", Width'Access);
      Add ("level", "level 2|3", Level'Access);
      Add ("drive", "drive 0|1 (GP4)", Drive'Access);
      Add ("pulse", "pulse US (GP5)", Pulse'Access);
   end Register;
end Tester_Commands;
