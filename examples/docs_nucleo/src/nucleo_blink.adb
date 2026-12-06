--  SPDX-License-Identifier: Apache-2.0
--  Blink the NUCLEO-G474RE's green user LED, LD2 on PA5, while the
--  blue user button B1 (PC13, high when pressed) is up; hold B1 to
--  stop it. SYSCLK runs at 150 MHz from HSI16 through the PLL.
with Keel;               use type Keel.Status;
with Keel.Clock;
with Keel.Clock.STM32G4; use Keel.Clock.STM32G4;
with Keel.GPIO;          use Keel.GPIO;
with Keel.GPIO.STM32G4;  use Keel.GPIO.STM32G4;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Nucleo_Blink is
   LD2   : Output_Pin (A, 5);
   B1    : Input_Pin (C, 13);
   Stat  : Keel.Status;
   Setup : Keel.Clock.PLL_Config;
   Found : Boolean;
   Next  : Time;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   --  SysTick ticks from SYSCLK: start it after any clock change
   Keel.Time.Bare.Start (Sys_Frequency);

   --  No Enable on the STM32G4: Claim turns the port's clock on
   Claim (LD2, (Initial => Low, Slew => Slow), Stat);
   Claim (B1, (Bias => Floating), Stat);   --  the board has its own pull-down
   Keel.Trace.Put_Line ("SYSCLK" & Sys_Frequency'Image & " Hz");

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (250);
      Keel.Time.Bare.Wait_Until (Next);
      if Get (B1) = Low then
         Set (LD2, (if Driven (LD2) = High then Low else High));
      end if;
   end loop;
end Nucleo_Blink;
