--  SPDX-License-Identifier: Apache-2.0
--  Print to the RTT console: text, numbers in decimal and hex, and
--  how many lines were dropped because no probe was reading.
with Interfaces;        use Interfaces;
with Keel;
with Keel.Clock.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Trace_Hello is
   Count : Unsigned_32 := 0;
   Stat  : Keel.Status;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.Trace.Put_Line ("Hello from Keel " & Keel.Version);
   loop
      Keel.Trace.Put ("count ");
      Keel.Trace.Put_Decimal (Count);
      Keel.Trace.Put (" = ");
      Keel.Trace.Put_Hex (Count);
      Keel.Trace.Put_Line (", dropped" & Keel.Trace.Dropped'Image);
      Count := Count + 1;
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (500));
   end loop;
end Trace_Hello;
