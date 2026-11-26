--  SPDX-License-Identifier: Apache-2.0
--  The four buttons, each between a pin and GND against the pin's
--  pull-up. The body is the board's.
with Keel;   use Keel;
with Macros; use Macros;

package Pad_Buttons is
   procedure Open (Stat : out Status);

   --  Every button's pin now: Low while pressed
   function Read return Levels;

   --  "GP2" on the Pico, "PB0" on the NUCLEO
   function Pin_Of (B : Button) return String;
end Pad_Buttons;
