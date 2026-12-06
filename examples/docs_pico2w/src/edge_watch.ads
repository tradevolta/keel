--  SPDX-License-Identifier: Apache-2.0
--  The button pin and its edge interrupt, IO_IRQ_BANK0 (IRQ 21),
--  for GPIO_Edges.
with Keel.GPIO.RP2350;
with Keel.Sync.Bare;

package Edge_Watch is
   Button  : Keel.GPIO.RP2350.Input_Pin (16);
   Pressed : Keel.Sync.Bare.Event;

   procedure Handler
     with Export, Convention => C, External_Name => "keel_isr_21";
end Edge_Watch;
