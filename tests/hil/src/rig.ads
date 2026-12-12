--  SPDX-License-Identifier: Apache-2.0
--  The rig's two links: the board under test's console and the
--  tester's. On the bench each is a serial port; with --sim each is
--  a model (package Sim).
package Rig is
   type Board is (DUT, Tester);

   --  Open the ports, or the models if Simulate
   procedure Open (DUT_Port, Tester_Port : String; Simulate : Boolean);
   procedure Close;

   procedure Send (To : Board; Line : String);

   --  The next whole line from a board, without its line end;
   --  Got False if none came within Timeout_Ms
   procedure Receive
     (From : Board; Line : out String; Last : out Natural;
      Got : out Boolean; Timeout_Ms : Positive);

   --  Put a book project on the board under test: tools/flash swd
   --  on the bench, a model's reboot with --sim. False if it failed.
   function Flash (Crate : String) return Boolean;
end Rig;
