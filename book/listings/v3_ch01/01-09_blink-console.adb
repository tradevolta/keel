--  SPDX-License-Identifier: Apache-2.0
--  Volume 3, Chapter 1: blink and console, one source for both
--  boards. The LED blinks twice a second, and the console prints a
--  line for every change, naming the board it was built for.
with Board;
with Keel;  use Keel;

procedure Blink_Console is
   Stat  : Status;
   Count : Natural := 0;
   On    : Boolean := False;

   procedure Stop is
   begin
      loop
         Board.Wait_Ms (1_000);
      end loop;
   end Stop;

begin
   Board.Initialize (Stat);
   if Stat /= Ok then
      Stop;
   end if;
   Board.Put_Line ("blink and console on " & Board.Name);

   loop
      On := not On;
      if On then
         Board.LED_On;
         Count := Count + 1;
         Board.Put_Line ("blink" & Count'Image & ": LED on");
      else
         Board.LED_Off;
         Board.Put_Line ("blink" & Count'Image & ": LED off");
      end if;
      Board.Wait_Ms (500);
   end loop;
end Blink_Console;
