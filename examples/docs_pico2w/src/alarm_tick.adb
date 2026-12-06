--  SPDX-License-Identifier: Apache-2.0
package body Alarm_Tick is
   procedure Handler is
   begin
      Keel.Timer.RP2350.Acknowledge (Tick);
      Keel.Sync.Bare.Signal (Fired);   --  wake the program
   end Handler;
end Alarm_Tick;
