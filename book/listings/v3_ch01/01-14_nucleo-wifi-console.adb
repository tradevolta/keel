--  SPDX-License-Identifier: Apache-2.0
--  Asks the board for Wi-Fi before it runs the application. The
--  NUCLEO-G474RE has no CYW43439, so this stops at compile time
--  with "NUCLEO-G474RE has no Wi-Fi".
with Keel.Boards.Nucleo_G474RE.WiFi;
with Blink_Console;

procedure WiFi_Console is
begin
   Blink_Console;
end WiFi_Console;
