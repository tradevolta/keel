--  SPDX-License-Identifier: Apache-2.0
--  A periodic loop that doesn't drift: each deadline is the last one
--  plus the period, not "now" plus the period. It also times how
--  long a piece of work takes.
with Keel;
with Keel.Clock.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Time_Periodic is
   Period : constant Time_Span := Milliseconds (100);
   Stat   : Keel.Status;
   Next   : Time;
   Start  : Time;
   Ticks  : Natural := 0;
   Sum    : Natural := 0;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   --  TIMER0 counts microseconds from clk_ref, here the 12 MHz crystal
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Period;
      Keel.Time.Bare.Wait_Until (Next);   --  sleeps (WFI) until then

      Start := Keel.Time.Bare.Clock;
      for I in 1 .. 1_000 loop            --  some work to time
         Sum := (Sum + I) mod 1_000_003;
      end loop;

      Ticks := Ticks + 1;
      if Ticks mod 10 = 0 then
         Keel.Trace.Put_Line
           ("t =" & Time'Image (Keel.Time.Bare.Clock) & " us, work took"
            & Time_Span'Image (Keel.Time.Bare.Clock - Start) & " us, sum"
            & Sum'Image);
      end if;
   end loop;
end Time_Periodic;
