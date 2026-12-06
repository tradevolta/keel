--  SPDX-License-Identifier: Apache-2.0
--  Start the watchdog with a 2 s timeout and feed it every 500 ms,
--  ten times; then stop feeding and let it reset the chip. After the
--  reset, Last_Cause says why the chip started.
with Keel;                  use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.Time;             use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Watchdog.RP2350;  use Keel.Watchdog.RP2350;

procedure Watchdog_Feed is
   Stat : Keel.Status;
   Next : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.Trace.Put_Line ("started after: " & Last_Cause'Image);

   Start (2_000, Stat);   --  milliseconds
   Keel.Trace.Put_Line ("watchdog: " & Stat'Image);

   Next := Keel.Time.Bare.Clock;
   for I in 1 .. 10 loop
      Next := Next + Milliseconds (500);
      Keel.Time.Bare.Wait_Until (Next);
      Feed;
      Keel.Trace.Put_Line ("fed" & I'Image & ","
                           & Remaining_us'Image & " us left");
   end loop;

   Keel.Trace.Put_Line ("not feeding any more: reset in 2 s");
   loop
      null;
   end loop;
end Watchdog_Feed;
