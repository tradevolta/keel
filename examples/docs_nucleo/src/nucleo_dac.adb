--  SPDX-License-Identifier: Apache-2.0
--  A slow triangle wave on the DAC's output, A2 (PA4): 0 V to 3 V and
--  back every 2 s. Watch it with a multimeter or a scope.
with Keel;               use type Keel.Status;
with Keel.Clock;
with Keel.Clock.STM32G4; use Keel.Clock.STM32G4;
with Keel.DAC.STM32G4;   use Keel.DAC.STM32G4;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Units;         use Keel.Units;

procedure Nucleo_DAC is
   Out_Pin : Output;
   Stat    : Keel.Status;
   Setup   : Keel.Clock.PLL_Config;
   Found   : Boolean;
   Next    : Time;
   Step    : Natural := 0;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   Claim (Out_Pin, Stat);
   Keel.Trace.Put_Line ("DAC on PA4: " & Stat'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (10);
      Keel.Time.Bare.Wait_Until (Next);
      Step := (Step + 1) mod 200;
      declare
         Up : constant Natural := (if Step < 100 then Step else 200 - Step);
      begin
         Set (Out_Pin, Volts'(0.03) * Up);   --  0.00 .. 3.00 V
      end;
   end loop;
end Nucleo_DAC;
