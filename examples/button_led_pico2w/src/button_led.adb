--  SPDX-License-Identifier: Apache-2.0
--  Button and LED on GP16/GP15. Press/release drive the LED; a click
--  toggles it; a double-click starts a slow blink; a hold turns it on.
with Board;
with Keel.Button;
with Keel.LED;
with Keel.Time;
with Keel.Time.Bare;

procedure Button_Led
  with SPARK_Mode => Off
is
   use Keel.Time;

   B : Keel.Button.Button;
   D : Keel.LED.LED;
   E : Keel.Button.Event;
   S : Keel.Status;

   procedure Boot_Signal is
   begin
      for I in 1 .. 3 loop
         Keel.LED.On (D, Board.LED_Line.all, S);
         Keel.Time.Bare.Wait_Until
           (Board.Now + Keel.Time.Milliseconds (120));
         Keel.LED.Off (D, Board.LED_Line.all, S);
         Keel.Time.Bare.Wait_Until
           (Board.Now + Keel.Time.Milliseconds (120));
      end loop;
   end Boot_Signal;
begin
   Board.Initialize;
   Keel.Button.Initialize (B);
   Keel.LED.Initialize (D, Board.LED_Line.all, Stat => S);
   Board.Check (S, "LED initialize");
   Boot_Signal;

   loop
      Keel.Button.Poll (B, Board.Button_Line.all, Board.Now, E);
      case E.Kind is
         when Keel.Button.None =>
            null;
         when Keel.Button.Pressed =>
            Keel.LED.On (D, Board.LED_Line.all, S);
         when Keel.Button.Released =>
            Keel.LED.Off (D, Board.LED_Line.all, S);
         when Keel.Button.Click =>
            Keel.LED.Toggle (D, Board.LED_Line.all, S);
         when Keel.Button.Double_Click =>
            Keel.LED.Blink
              (D, Board.LED_Line.all,
               Keel.Time.Milliseconds (250), 50, Board.Now, S);
         when Keel.Button.Hold =>
            Keel.LED.On (D, Board.LED_Line.all, S);
      end case;

      Keel.LED.Update (D, Board.LED_Line.all, Board.Now, S);
      Keel.Time.Bare.Wait_Until (Board.Now + Keel.Time.Milliseconds (10));
   end loop;
end Button_Led;
