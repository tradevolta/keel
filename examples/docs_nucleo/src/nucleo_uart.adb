--  SPDX-License-Identifier: Apache-2.0
--  Talk over the ST-LINK's virtual COM port: LPUART1 on PA2/PA3,
--  115 200 8N1. Plug in the NUCLEO's USB cable and open /dev/ttyACM0
--  (or the COM port). Characters typed come back, and a line prints
--  every 5 s.
with Keel;                  use type Keel.Status;
with Keel.Bus.UART.STM32G4; use Keel.Bus.UART.STM32G4;
with Keel.Clock;
with Keel.Clock.STM32G4;    use Keel.Clock.STM32G4;
with Keel.Time;             use Keel.Time;
with Keel.Time.Bare;

procedure Nucleo_UART is
   Stat  : Keel.Status;
   Setup : Keel.Clock.PLL_Config;
   Found : Boolean;
   C     : Character;
   Got   : Boolean;
   Next  : Time;
begin
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   Open (LPUART1, Baud => 115_200, Stat => Stat);
   Write (LPUART1, "NUCLEO says hello: " & Stat'Image & ASCII.CR & ASCII.LF);

   Next := Keel.Time.Bare.Clock + Milliseconds (5_000);
   loop
      Read (LPUART1, C, Got);
      if Got then
         Write (LPUART1, [C]);
      end if;
      if Keel.Time.Bare.Clock >= Next then
         Write (LPUART1, ASCII.CR & ASCII.LF & "uptime"
                & Time'Image (Keel.Time.Bare.Clock / 1_000_000) & " s"
                & ASCII.CR & ASCII.LF);
         Next := Next + Milliseconds (5_000);
      end if;
   end loop;
end Nucleo_UART;
