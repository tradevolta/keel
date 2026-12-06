--  SPDX-License-Identifier: Apache-2.0
--  Count a quadrature encoder on A0 (PA0) and A1 (PA1) with TIM2 in
--  encoder mode: the timer counts every edge in hardware.
with Keel;               use type Keel.Status;
with Keel.Clock;
with Keel.Clock.STM32G4; use Keel.Clock.STM32G4;
with Keel.Encoder;       use Keel.Encoder;
with Keel.Encoder.STM32G4;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Nucleo_Encoder is
   Knob  : Keel.Encoder.STM32G4.Counter;
   Stat  : Keel.Status;
   Setup : Keel.Clock.PLL_Config;
   Found : Boolean;
   Old   : Count := 0;
   Now   : Count;
   Next  : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   Keel.Encoder.STM32G4.Open (Knob, Stat);
   Keel.Trace.Put_Line ("TIM2 encoder: " & Stat'Image);
   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (200);
      Keel.Time.Bare.Wait_Until (Next);
      Now := Keel.Encoder.STM32G4.Read (Knob);
      Keel.Trace.Put_Line ("count" & Now'Image & ", moved"
                           & Movement'Image (Moved (Old, Now)));
      Old := Now;
   end loop;
end Nucleo_Encoder;
