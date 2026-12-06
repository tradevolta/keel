--  SPDX-License-Identifier: Apache-2.0
package body Edge_Watch is
   use Keel.GPIO.RP2350;

   procedure Handler is
      E : constant Edges := Seen (Button);
   begin
      Acknowledge (Button, E);   --  clear what was latched
      if E.Falling then
         Keel.Sync.Bare.Signal (Pressed);
      end if;
   end Handler;
end Edge_Watch;
