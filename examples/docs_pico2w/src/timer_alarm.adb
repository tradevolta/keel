--  SPDX-License-Identifier: Apache-2.0
--  A hardware alarm 500 ms ahead, its interrupt, and an event that
--  the program sleeps on until the handler signals it.
with Alarm_Tick;        use Alarm_Tick;
with Keel;              use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.Interrupts;
with Keel.Sync.Bare;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Timer.RP2350; use Keel.Timer.RP2350;
with Keel.Trace;

procedure Timer_Alarm is
   IRQ  : constant Keel.Interrupts.IRQ := IRQ_Of (0);
   Stat : Keel.Status;
   Due  : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);

   Claim (Tick, Stat);
   Keel.Trace.Put_Line ("alarm 0: " & Stat'Image);
   --  The NVIC side is the program's: priority, then enable
   Keel.Interrupts.Set_Priority (IRQ, 8);
   Keel.Interrupts.Clear_Pending (IRQ);
   Keel.Interrupts.Enable (IRQ);

   Due := Keel.Time.Bare.Clock;
   loop
      Due := Due + Milliseconds (500);
      Set (Tick, Due);
      --  Sleep until the handler signals, or give up after a second
      Keel.Sync.Bare.Wait (Fired, Due + Milliseconds (1_000), Stat);
      Keel.Trace.Put_Line
        ("alarm: " & Stat'Image & ", late by"
         & Time_Span'Image (Keel.Time.Bare.Clock - Due) & " us");
   end loop;
end Timer_Alarm;
