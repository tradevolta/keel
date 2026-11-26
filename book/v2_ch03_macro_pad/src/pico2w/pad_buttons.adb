--  SPDX-License-Identifier: Apache-2.0
--  The macro keys on the Pico 2 W: GP2 (pin 4), GP3 (pin 5), GP6
--  (pin 9) and GP7 (pin 10), each to GND (pin 8) through a button,
--  against the pin's pull-up
with Keel.GPIO;        use Keel.GPIO;
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;

package body Pad_Buttons is
   Key_1 : Input_Pin (2);
   Key_2 : Input_Pin (3);
   Key_3 : Input_Pin (6);
   Key_4 : Input_Pin (7);

   procedure Open (Stat : out Status) is
   begin
      Claim (Key_1, (Bias => Pull_Up), Stat);
      if Stat = Ok then
         Claim (Key_2, (Bias => Pull_Up), Stat);
      end if;
      if Stat = Ok then
         Claim (Key_3, (Bias => Pull_Up), Stat);
      end if;
      if Stat = Ok then
         Claim (Key_4, (Bias => Pull_Up), Stat);
      end if;
   end Open;

   function Read return Levels is
     ([Get (Key_1), Get (Key_2), Get (Key_3), Get (Key_4)]);

   function Pin_Of (B : Button) return String is
     (case B is
         when 1 => "GP2", when 2 => "GP3",
         when 3 => "GP6", when 4 => "GP7");
end Pad_Buttons;
