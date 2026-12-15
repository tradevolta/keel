--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W board composition root for this slice. The board owns
--  the controller and the two lines; the application only sees logical
--  button and LED capabilities.
with Keel;
with Keel.IO;
with Keel.Time;

package Board
  with SPARK_Mode => Off
is
   procedure Initialize;
   function Now return Keel.Time.Time;
   function Button_Line return not null access Keel.IO.Line;
   function LED_Line return not null access Keel.IO.Line;
   procedure Check (Stat : Keel.Status; What : String);
end Board;
