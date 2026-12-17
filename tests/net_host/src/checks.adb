--  SPDX-License-Identifier: Apache-2.0
with Ada.Text_IO; use Ada.Text_IO;
package body Checks is
   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
      if OK then
         Passed := Passed + 1;
      else
         Failures := Failures + 1;
      end if;
   end Check;
end Checks;
