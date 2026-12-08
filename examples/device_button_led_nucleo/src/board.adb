--  SPDX-License-Identifier: Apache-2.0
with Keel;
with Keel.Clock;
with Keel.Clock.STM32G4;
with Keel.Time.Bare;
with Keel.Trace;

package body Board is
   use type Keel.Device.Status;

   Controller : aliased Keel.Device.Gpio.STM32G4.Controller;

   procedure Initialize is
      Setup : Keel.Clock.PLL_Config;
      Found : Boolean;
      Stat  : Keel.Status;
   begin
      Keel.Trace.Initialize;
      Keel.Clock.Solve
        (Keel.Clock.STM32G4.PLL, Keel.Clock.STM32G4.HSI16,
         150_000_000, False, Setup, Found);
      if Found then
         Keel.Clock.STM32G4.Run_From_PLL (Setup, Stat);
      end if;
      --  SysTick ticks from SYSCLK: start it after any clock change
      Keel.Time.Bare.Start (Keel.Clock.STM32G4.Sys_Frequency);
   end Initialize;

   function Gpio
     return not null access Keel.Device.Gpio.Controller'Class
   is (Controller'Access);

   function Now return Keel.Time.Time is (Keel.Time.Bare.Clock);

   procedure Wait_Until (T : Keel.Time.Time) is
   begin
      Keel.Time.Bare.Wait_Until (T);
   end Wait_Until;

   procedure Check (Stat : Keel.Device.Status; What : String) is
   begin
      if Stat /= Keel.Device.Ok then
         Keel.Trace.Put_Line
           ("button_led: " & What & ": " & Stat'Image);
         loop
            null;
         end loop;
      end if;
   end Check;
end Board;
