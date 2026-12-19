--  SPDX-License-Identifier: Apache-2.0
--  Board: what the blink-and-console application needs from a board.
--  Each board has a body of its own, src/pico2w/board.adb or, in the
--  NUCLEO crate, src/board.adb, and both take their pins from
--  keel_boards. The application itself names no pin.
with Keel;  use Keel;

package Board is
   --  The board's name, from its description
   function Name return String;

   --  Clocks, time, the LED and the console, from the description
   procedure Initialize (Stat : out Status);

   procedure LED_On;
   procedure LED_Off;

   --  One line on the console, with CR LF
   procedure Put_Line (Text : String);

   --  Wait Ms milliseconds
   procedure Wait_Ms (Ms : Natural);
end Board;
