--  SPDX-License-Identifier: Apache-2.0
--  Classic CAN on FDCAN1 (PA11 RX, PA12 TX; a transceiver such as an
--  SN65HVD230 goes between them and the bus) at 500 kbit/s. In
--  internal loopback, the controller hears its own frames, so this
--  runs with nothing attached; use Normal on a real bus.
with Interfaces;          use type Interfaces.Unsigned_8;
with Keel;                use type Keel.Status;
with Keel.Bus.CAN;        use Keel.Bus.CAN;
with Keel.Bus.CAN.STM32G4; use Keel.Bus.CAN.STM32G4;
with Keel.Clock;
with Keel.Clock.STM32G4;  use Keel.Clock.STM32G4;
with Keel.Time;           use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure Nucleo_CAN is
   Bus    : Controller (FDCAN1);
   Result : Keel.Status;
   Setup  : Keel.Clock.PLL_Config;
   Found  : Boolean;
   Stat   : Keel.Bus.CAN.Status;
   F      : Frame;
   Got    : Boolean;
   H      : Health;
   N      : Byte := 0;
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Result);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   Open (Bus, Rate => 500_000, Run => Loopback, Result => Result);
   Keel.Trace.Put_Line ("FDCAN1: " & Result'Image);

   loop
      N := N + 1;
      Send (Bus, (Id => Ext (16#18FF_1234#), Length => 1,
                  Data => [N, others => 0], others => <>), Stat);
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (500));
      loop
         Receive (Bus, F, Got);
         exit when not Got;
         Keel.Trace.Put_Line ("frame, length" & F.Length'Image & ", data"
                              & F.Data (0)'Image);
      end loop;
      Check (Bus, H);
      if H.State = Bus_Off then
         Restart (Bus);
      end if;
      Keel.Trace.Put_Line ("send: " & Stat'Image & ", " & H.State'Image);
   end loop;
end Nucleo_CAN;
