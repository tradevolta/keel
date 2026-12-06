--  SPDX-License-Identifier: Apache-2.0
package body Lamp_Logic is
   procedure Flash (Lamp : in out Pins.Pin; Count : Natural) is
   begin
      for I in 1 .. Count loop
         Pins.Set (Lamp, Keel.GPIO.High);
         Pause;
         Pins.Set (Lamp, Keel.GPIO.Low);
         Pause;
      end loop;
   end Flash;
end Lamp_Logic;
