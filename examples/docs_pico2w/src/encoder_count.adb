--  SPDX-License-Identifier: Apache-2.0
--  Count a quadrature encoder (a rotary knob, or a motor's Hall
--  encoder) with A on GP14 and B on GP15. A PIO state machine counts
--  every edge, so the program only reads the count: here ten times a
--  second, with the movement and the speed over the last second.
with Keel;
with Keel.Clock.RP2350;
with Keel.Encoder;       use Keel.Encoder;
with Keel.Encoder.RP2350;
with Keel.GPIO.RP2350;
with Keel.PIO.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Encoder_Count is
   Knob   : Keel.Encoder.RP2350.Counter (B => 0, M => 0, A => 14);
   Last   : Window (Length => 10);   --  the last 10 reads: one second
   Now    : Count;
   Over   : Movement;
   Stat   : Keel.Status;
   Next   : Time;
   --  Counts per turn: 4 edges a step times 24 steps, a typical knob
   Turn   : constant Per_Turn := (Num => 96, Den => 1);
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PIO.RP2350.Enable (0);

   Keel.Encoder.RP2350.Open (Knob, Stat);   --  pull-ups on A and B
   Keel.Trace.Put_Line ("encoder on GP14/GP15: " & Stat'Image);
   Keel.Encoder.RP2350.Read (Knob, Now, Stat);
   Last := Start (10, Now);

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (100);
      Keel.Time.Bare.Wait_Until (Next);
      Keel.Encoder.RP2350.Read (Knob, Now, Stat);
      Push (Last, Now, Over);   --  movement over the window
      Keel.Trace.Put_Line
        ("count" & Now'Image & ", moved" & Over'Image
         & " in 1 s, speed"
         & Deci_RPM'Image (Speed (Over, 1_000_000, Turn)) & " deci-rpm");
   end loop;
end Encoder_Count;
