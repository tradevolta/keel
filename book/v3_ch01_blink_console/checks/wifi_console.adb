--  SPDX-License-Identifier: Apache-2.0
--  Asks the board for Wi-Fi before it runs the application. Built
--  with the Pico 2 W's check it builds; with the NUCLEO-G474RE's it
--  stops at compile time, because that board has no CYW43439.
with Keel.Boards.Pico_2_W.WiFi;
with Blink_Console;

procedure WiFi_Console is
begin
   Blink_Console;
end WiFi_Console;
