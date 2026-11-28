--  SPDX-License-Identifier: Apache-2.0
package body Keel.DMA.Ping_Pong
  with SPARK_Mode
is
   procedure Catch_Up (C : in out Cursor; Rounds : Natural) is
   begin
      C := (Next => Rounds - 1, Lost => C.Lost + (Rounds - 1 - C.Next));
   end Catch_Up;

   procedure Finish
     (C : in out Cursor; Rounds_Now : Natural; Kept : out Boolean) is
   begin
      Kept := Rounds_Now <= C.Next + 1;
      C := (Next => C.Next + 1,
            Lost => (if Kept then C.Lost else C.Lost + 1));
   end Finish;
end Keel.DMA.Ping_Pong;
