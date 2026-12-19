--  SPDX-License-Identifier: Apache-2.0
--  Keel.Boards.Nucleo_G474RE.BLE: fails the build when
--  the NUCLEO-G474RE is asked for Bluetooth LE. A program that needs
--  Bluetooth LE says "with" this package, and then builds only
--  for a board that has it. The message is a literal, as
--  RM 4.9 requires. This directory is not part of the
--  library, because the packages for missing features
--  would stop the library's own build.
package Keel.Boards.Nucleo_G474RE.BLE
  with Pure
is
   pragma Compile_Time_Error
     (not Keel.Boards.Nucleo_G474RE.Has_BLE,
      "NUCLEO-G474RE has no Bluetooth LE");
end Keel.Boards.Nucleo_G474RE.BLE;
