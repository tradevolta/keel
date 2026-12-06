--  SPDX-License-Identifier: Apache-2.0
--  Blink an LED on GP15 (through a 330 ohm resistor to GND) twice a
--  second, and say so on the RTT console.
with Keel;             use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.GPIO;        use Keel.GPIO;
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;
with Keel.Time;        use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure GPIO_Blink is
   LED  : Output_Pin (15);
   Stat : Keel.Status;
   Next : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   Claim (LED, (Initial => Low, Slew => Slow), Stat);
   if Stat /= Keel.Ok then
      Keel.Trace.Put_Line ("GP15: " & Stat'Image);
      loop
         null;
      end loop;
   end if;

   Keel.Trace.Put_Line ("blinking GP15");
   Next := Keel.Time.Bare.Clock;
   loop
      Set (LED, (if Driven (LED) = High then Low else High));
      Next := Next + Milliseconds (250);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end GPIO_Blink;
