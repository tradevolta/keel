--  SPDX-License-Identifier: Apache-2.0
--  The macro keys on the NUCLEO-G474RE: D2 (PA10), D3 (PB3), D4
--  (PB5) and D7 (PA8) on the Arduino header, each to GND through a
--  button, against the pin's pull-up
with Keel.GPIO;         use Keel.GPIO;
with Keel.GPIO.STM32G4; use Keel.GPIO.STM32G4;

package body Pad_Buttons is
   Key_1 : Input_Pin (Port => A, Pin => 10);
   Key_2 : Input_Pin (Port => B, Pin => 3);
   Key_3 : Input_Pin (Port => B, Pin => 5);
   Key_4 : Input_Pin (Port => A, Pin => 8);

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
         when 1 => "D2 (PA10)", when 2 => "D3 (PB3)",
         when 3 => "D4 (PB5)",  when 4 => "D7 (PA8)");
end Pad_Buttons;
