--  SPDX-License-Identifier: Apache-2.0
--  Blink GP15 briefly every 5 s and sleep in between. Wait_Until
--  picks the deepest mode the policy allows that is worth its wake-up
--  cost for the time left. A count in a POWMAN scratch word survives
--  even a switched-core power down.
with Keel;               use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.GPIO;          use Keel.GPIO;
with Keel.GPIO.RP2350;   use Keel.GPIO.RP2350;
with Keel.Power;         use Keel.Power;
with Keel.Power.RP2350;
with Keel.RTC;
with Keel.RTC.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Power_Sleep is
   package Power renames Keel.Power.RP2350;
   package AON renames Keel.RTC.RP2350;
   use type Power.Word;

   LED  : Output_Pin (15);
   Stat : Keel.Status;
   Next : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   if not AON.Running then
      AON.Start (Keel.RTC.Join ((others => <>)));
   end if;
   Power.Initialize;            --  needs the always-on timer running
   Keel.Trace.Put_Line ("last wake: " & Power.Last_Wake'Image);
   Power.Set_Policy ((Deepest => Dormant, Wake => Power.Default_Costs));

   Keel.GPIO.RP2350.Enable;
   Claim (LED, (Initial => Low, Slew => Slow), Stat);

   Next := Keel.Time.Bare.Clock;
   loop
      Power.Retain (0, Power.Retained (0) + 1);
      Keel.Trace.Put_Line ("awake, count" & Power.Retained (0)'Image);
      Set (LED, High);
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (50));
      Set (LED, Low);
      Next := Next + Milliseconds (5_000);
      Power.Wait_Until (Next);   --  sleeps, or goes dormant, until Next
   end loop;
end Power_Sleep;
