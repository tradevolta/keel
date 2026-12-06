--  SPDX-License-Identifier: Apache-2.0
--  Fade an LED on D5 (PB4, TIM3 channel 1, alternate function 2) at
--  1 kHz, and drive a servo on D10 (PB6, TIM4 channel 1) at 50 Hz.
with Keel;               use type Keel.Status;
with Keel.Clock;
with Keel.Clock.STM32G4; use Keel.Clock.STM32G4;
with Keel.GPIO.STM32G4;  use Keel.GPIO.STM32G4;
with Keel.PWM;           use Keel.PWM;
with Keel.PWM.STM32G4;   use Keel.PWM.STM32G4;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Units;         use Keel.Units;

procedure Nucleo_PWM is
   subtype Output is Keel.PWM.STM32G4.Output;

   LED      : Output (TIM3, 1, B, 4);
   Servo    : Output (TIM4, 1, B, 6);
   Timer_AF : constant Alternate_Function := 2;
   Light    : Setting;
   Pulse    : Setting;
   Stat     : Keel.Status;
   Setup    : Keel.Clock.PLL_Config;
   Found    : Boolean;
   Next     : Time;
   Step     : Natural := 0;
begin
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   --  Trailing edge: these timers have no phase-correct mode in Keel
   Solve (Timer_Limits, Hertz (Sys_Frequency), "1 kHz", Trailing_Edge,
          Light, Stat);
   Claim (LED, Light, Timer_AF, Stat);
   Solve (Timer_Limits, Hertz (Sys_Frequency), "50 Hz", Trailing_Edge,
          Pulse, Stat);
   Claim (Servo, Pulse, Timer_AF, Stat);

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (10);
      Keel.Time.Bare.Wait_Until (Next);
      Step := (Step + 1) mod 200;
      declare
         Up : constant Natural := (if Step < 100 then Step else 200 - Step);
      begin
         Set_Level (LED, Level_For (Setting_Of (LED),
                                    Duty (Float (Up) / 100.0)));
         Set_Level (Servo, Width_Level (Setting_Of (Servo),
                                        Micro_Seconds (1_000 + 10 * Up)));
      end;
   end loop;
end Nucleo_PWM;
