--  SPDX-License-Identifier: Apache-2.0
--  Sleep until a falling edge on GP16 (a button to GND) wakes the
--  program through IO_IRQ_BANK0. No polling.
with Edge_Watch;       use Edge_Watch;
with Keel;             use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.GPIO;        use Keel.GPIO;
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;
with Keel.Interrupts;  use Keel.Interrupts;
with Keel.Sync.Bare;
with Keel.Time.Bare;
with Keel.Trace;

procedure GPIO_Edges is
   Stat  : Keel.Status;
   Count : Natural := 0;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   Claim (Button, (Bias => Pull_Up), Stat);
   Keel.Trace.Put_Line ("GP16: " & Stat'Image);
   Watch (Button, (Falling => True, Rising => False));
   Set_Priority (IO_IRQ_BANK0, 8);
   Clear_Pending (IO_IRQ_BANK0);
   Enable (IO_IRQ_BANK0);

   loop
      Keel.Sync.Bare.Wait (Pressed);   --  WFI until the handler signals
      Count := Count + 1;
      Keel.Trace.Put_Line ("falling edge" & Count'Image);
   end loop;
end GPIO_Edges;
