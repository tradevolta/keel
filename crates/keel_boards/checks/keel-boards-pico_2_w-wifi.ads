--  SPDX-License-Identifier: Apache-2.0
--  Keel.Boards.Pico_2_W.WiFi: fails the build when
--  the Pico 2 W is asked for Wi-Fi. A program that needs
--  Wi-Fi says "with" this package, and then builds only
--  for a board that has it. The message is a literal, as
--  RM 4.9 requires. This directory is not part of the
--  library, because the packages for missing features
--  would stop the library's own build.
package Keel.Boards.Pico_2_W.WiFi
  with Pure
is
   pragma Compile_Time_Error
     (not Keel.Boards.Pico_2_W.Has_WiFi,
      "Pico 2 W has no Wi-Fi");
end Keel.Boards.Pico_2_W.WiFi;
