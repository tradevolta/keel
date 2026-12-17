--  SPDX-License-Identifier: Apache-2.0
--  The count every test package adds to
package Checks is
   Passed   : Natural := 0;
   Failures : Natural := 0;
   procedure Check (Name : String; OK : Boolean);
end Checks;
