--  SPDX-License-Identifier: Apache-2.0
--  Macro pad + console: one USB device that is a keyboard of four
--  macro keys and a serial port running Chapter 15's keelsh. The
--  shell starts each time a terminal opens the port; the keys are
--  sampled once a millisecond, terminal or not.
with Board;
with Commands;
with Console_Log;   use Console_Log;
with Console_Shell;
with Keel;          use Keel;
with Macros;
with Pad_Buttons;
with Pad_Commands;
with Pad_USB;
with USB_Port;

procedure Macro_Pad is
   Keys     : Status;
   Was_Open : Boolean := False;
   Tick     : Natural := 0;
begin
   Board.Initialize;
   Commands.Register_All;
   Pad_Commands.Register;
   Pad_Buttons.Open (Keys);
   loop
      if Pad_USB.Console.Is_Open and then not Was_Open then
         Console_Shell.Start ("macro pad, keel " & Keel.Version & " on "
                              & Board.Name & ", " & USB_Port.Name);
         if Keys /= Ok then
            Log.Error ("buttons: " & Keys'Image);
         end if;
      end if;
      Was_Open := Pad_USB.Console.Is_Open;
      Console_Shell.Poll;
      if Keys = Ok and then Board.Uptime_Ms /= Tick then
         Tick := Board.Uptime_Ms;
         Macros.Sample (Pad_Buttons.Read);
      end if;
      Board.Idle;
   end loop;
end Macro_Pad;
