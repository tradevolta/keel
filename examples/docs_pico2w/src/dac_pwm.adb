--  SPDX-License-Identifier: Apache-2.0
--  A voltage out on the Pico 2 W, which has no DAC: PWM at 100 kHz on
--  GP15 through an RC low-pass filter (1 kohm and 100 nF, corner
--  about 1.6 kHz) makes a steady voltage on the capacitor. It steps
--  0.5 V, 1.0 V, ... 3.0 V, one step a second; measure it with a
--  multimeter across the capacitor.
with Keel;              use type Keel.Status;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.DAC;
with Keel.DAC.PWM_Adapter;
with Keel.GPIO.RP2350;
with Keel.PWM;          use Keel.PWM;
with Keel.PWM.RP2350;   use Keel.PWM.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Units;        use Keel.Units;

procedure DAC_PWM is
   subtype Output is Keel.PWM.RP2350.Output;
   package DAC is new Keel.DAC.PWM_Adapter
     (Output, Setting_Of, Set_Level, Supply => "3.3 V");

   Pin   : Output (15);
   Fast  : Setting;
   Stat  : Keel.Status;
   Level : Volts := 0.0;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PWM.RP2350.Enable;

   Solve (Slice_Limits, Hertz (Sys_Frequency), "100 kHz", Trailing_Edge,
          Fast, Stat);
   Claim (Pin, Fast, Stat);
   Keel.Trace.Put_Line ("PWM DAC on GP15: " & Stat'Image
                        & ", ripple about"
                        & Volts'Image (Keel.DAC.Ripple ("3.3 V", "100 kHz",
                                                        1_000, 100))
                        & " V");
   loop
      Level := (if Level >= 3.0 then 0.5 else Level + 0.5);
      DAC.Set (Pin, Level);
      Keel.Trace.Put_Line ("set" & Volts'Image (Level) & " V");
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (1_000));
   end loop;
end DAC_PWM;
