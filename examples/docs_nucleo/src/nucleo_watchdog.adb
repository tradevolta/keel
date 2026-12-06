--  SPDX-License-Identifier: Apache-2.0
--  The independent watchdog and the backup-domain words: a boot
--  counter in TAMP_BKP0R survives the watchdog's reset. It feeds the
--  watchdog five times, then stops and lets it fire.
with Keel;                  use type Keel.Status;
with Keel.Clock;
with Keel.Clock.STM32G4;    use Keel.Clock.STM32G4;
with Keel.Power.STM32G4;
with Keel.Time;             use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Watchdog.STM32G4; use Keel.Watchdog.STM32G4;

procedure Nucleo_Watchdog is
   package Power renames Keel.Power.STM32G4;
   use type Power.Word;

   Stat  : Keel.Status;
   Setup : Keel.Clock.PLL_Config;
   Found : Boolean;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   Power.Initialize;   --  opens the backup domain for writing
   Power.Retain (0, Power.Retained (0) + 1);
   Keel.Trace.Put_Line ("boot" & Power.Retained (0)'Image & ", cause "
                        & Last_Cause'Image);

   Start (1_000, Stat);
   Keel.Trace.Put_Line ("IWDG, 1 s: " & Stat'Image);
   for I in 1 .. 5 loop
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (500));
      Feed;
   end loop;
   Keel.Trace.Put_Line ("no more feeding");
   loop
      null;
   end loop;
end Nucleo_Watchdog;
