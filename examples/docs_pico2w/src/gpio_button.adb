--  SPDX-License-Identifier: Apache-2.0
--  A push button from GP16 to GND toggles the LED on GP15. The pin's
--  pull-up holds it high; a press reads Low. The button is sampled
--  once a millisecond and debounced over 5 samples.
with Keel;               use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.GPIO;          use Keel.GPIO;
with Keel.GPIO.Debounce; use Keel.GPIO.Debounce;
with Keel.GPIO.RP2350;   use Keel.GPIO.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure GPIO_Button is
   Button  : Input_Pin (16);
   LED     : Output_Pin (15);
   Bounce  : Debouncer (Samples => 5);
   Changed : Boolean;
   Presses : Natural := 0;
   Stat    : Keel.Status;
   Next    : Time;

   procedure Check (What : String) is
   begin
      if Stat /= Keel.Ok then
         Keel.Trace.Put_Line (What & ": " & Stat'Image);
         loop
            null;
         end loop;
      end if;
   end Check;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   Claim (Button, (Bias => Pull_Up), Stat);
   Check ("GP16");
   Claim (LED, (Initial => Low, Slew => Slow), Stat);
   Check ("GP15");
   Reset (Bounce, To => High);   --  the idle level, with the pull-up

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (1);
      Keel.Time.Bare.Wait_Until (Next);
      Sample (Bounce, Get (Button), Changed);
      if Changed and then Is_Active (Stable (Bounce), Active_Low) then
         Presses := Presses + 1;
         Set (LED, (if Driven (LED) = High then Low else High));
         Keel.Trace.Put_Line ("press" & Presses'Image);
      end if;
   end loop;
end GPIO_Button;
