--  SPDX-License-Identifier: Apache-2.0
--  Fade an LED on GP15 up and down with PWM at 1 kHz, and drive a
--  hobby servo on GP4 (50 Hz, 1 to 2 ms pulses).
with Keel;              use type Keel.Status;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.PWM;          use Keel.PWM;
with Keel.PWM.RP2350;   use Keel.PWM.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Units;        use Keel.Units;

procedure PWM_Fade is
   subtype Output is Keel.PWM.RP2350.Output;

   LED   : Output (15);
   Servo : Output (4);
   Light : Setting;
   Pulse : Setting;
   Stat  : Keel.Status;
   Next  : Time;
   Step  : Natural := 0;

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
   Start_Crystal (Stat);
   Check ("crystal");
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PWM.RP2350.Enable;

   --  Solve picks the divider and the top count for a frequency
   Solve (Slice_Limits, Hertz (Sys_Frequency), "1 kHz",
          Trailing_Edge, Light, Stat);
   Check ("1 kHz");
   Claim (LED, Light, Stat);
   Check ("GP15");

   Solve (Slice_Limits, Hertz (Sys_Frequency), "50 Hz",
          Trailing_Edge, Pulse, Stat);
   Check ("50 Hz");
   Claim (Servo, Pulse, Stat);
   Check ("GP4");
   Keel.Trace.Put_Line ("LED at" & Keel.PWM.Output (Light)'Image & " Hz, top"
                        & Top (Light)'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (10);
      Keel.Time.Bare.Wait_Until (Next);
      Step := (Step + 1) mod 200;
      declare
         --  0 .. 1 .. 0 over two seconds
         Up : constant Natural := (if Step < 100 then Step else 200 - Step);
         D  : constant Duty := Duty (Float (Up) / 100.0);
      begin
         Set_Level (LED, Level_For (Setting_Of (LED), D));
         --  1000 us to 2000 us: one end of the servo to the other
         Set_Level (Servo, Width_Level (Setting_Of (Servo),
                                        Micro_Seconds (1_000 + 10 * Up)));
      end;
   end loop;
end PWM_Fade;
