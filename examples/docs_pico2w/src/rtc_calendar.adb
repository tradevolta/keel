--  SPDX-License-Identifier: Apache-2.0
--  A calendar clock on the RP2350's always-on timer. It is set once,
--  keeps counting through sleep and watchdog resets, and prints the
--  date and time every second.
with Keel;
with Keel.Clock.RP2350;
with Keel.RTC;           use Keel.RTC;
with Keel.RTC.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure RTC_Calendar is
   package AON renames Keel.RTC.RP2350;

   First : constant Date_Time :=
     (Year => 2026, Month => 12, Day => 6, Hour => 9, Minute => 30,
      others => 0);
   Stat  : Keel.Status;
   Next  : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);

   if not AON.Running then   --  only after a power-on
      AON.Start (Join (First));
   end if;
   AON.Use_Crystal;          --  steadier than LPOSC while awake

   Next := Keel.Time.Bare.Clock;
   loop
      Keel.Trace.Put_Line (Image (Split (AON.Now)));   --  2026-12-06 09:30:00
      Next := Next + Milliseconds (1_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end RTC_Calendar;
