--  SPDX-License-Identifier: Apache-2.0
--  TIMER0's alarm 0 and its interrupt handler, for Timer_Alarm. A
--  handler is a library-level procedure exported as keel_isr_N.
with Keel.Sync.Bare;
with Keel.Timer.RP2350;

package Alarm_Tick is
   Tick : Keel.Timer.RP2350.Alarm (0);
   Fired : Keel.Sync.Bare.Event;

   procedure Handler
     with Export, Convention => C, External_Name => "keel_isr_0";
end Alarm_Tick;
