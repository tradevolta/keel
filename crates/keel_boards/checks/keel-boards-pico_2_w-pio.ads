--  SPDX-License-Identifier: Apache-2.0
--  Keel.Boards.Pico_2_W.PIO: fails the build when
--  the Pico 2 W is asked for PIO. A program that needs
--  PIO says "with" this package, and then builds only
--  for a board that has it. The message is a literal, as
--  RM 4.9 requires. This directory is not part of the
--  library, because the packages for missing features
--  would stop the library's own build.
package Keel.Boards.Pico_2_W.PIO
  with Pure
is
   pragma Compile_Time_Error
     (not Keel.Boards.Pico_2_W.Has_PIO,
      "Pico 2 W has no PIO");
end Keel.Boards.Pico_2_W.PIO;
