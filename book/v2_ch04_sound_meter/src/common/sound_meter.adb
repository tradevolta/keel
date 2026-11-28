--  SPDX-License-Identifier: Apache-2.0
--  The sound-level meter: Chapter 15's shell from Volume 1, the
--  meter's audio every time round the loop, and Chapter 16's display
--  four times a second, except while the chime plays.
with Board;
with Commands;
with Console_Log;     use Console_Log;
with Console_Shell;
with Display;
with Keel;            use Keel;
with Meter;
with Meter_Commands;

procedure Sound_Meter is
   Frame_Ms : constant := 250;
   Mic, Speaker, Screen : Status;
   Shown_At : Natural := 0;
   Now      : Natural;
begin
   Board.Initialize;
   Commands.Register_All;
   Meter_Commands.Register;
   Display.Initialize (Screen);
   Meter.Start (Mic, Speaker);
   Console_Shell.Start ("sound-level meter, keel " & Keel.Version
                        & " on " & Board.Name & ", " & Display.Name);
   if Mic /= Ok then
      Log.Error ("mic: " & Mic'Image);
   end if;
   if Speaker /= Ok then
      Log.Error ("speaker: " & Speaker'Image);
   end if;
   if Screen /= Ok then
      Log.Error ("display: " & Screen'Image);
   end if;
   loop
      Console_Shell.Poll;
      Meter.Poll;
      Now := Board.Uptime_Ms;
      if Display.Is_Ready and then not Meter.Chiming
        and then (Now - Shown_At >= Frame_Ms or else Now < Shown_At)
      then
         Display.Show (Meter.Current);
         Shown_At := Now;
      else
         Board.Idle;
      end if;
   end loop;
end Sound_Meter;
