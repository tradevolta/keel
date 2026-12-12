--  SPDX-License-Identifier: Apache-2.0
--  Models of the rig's two boards, for --sim: enough of each that
--  the runner's every step can be tried without hardware. The board
--  under test knows the Volume 2 projects' banners and Chapter 9's
--  selftest, whose checks that need no board run here for real;
--  its LED, GP15, is wired to the tester's GP2, as on the bench.
--  Nothing here measures anything.
package Sim is
   procedure Reset;
   function Boot (Crate : String) return Boolean;
   procedure Send (To_DUT : Boolean; Line : String);
   procedure Receive
     (From_DUT : Boolean; Line : out String; Last : out Natural;
      Got : out Boolean);
end Sim;
