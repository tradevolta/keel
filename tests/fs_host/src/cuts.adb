--  SPDX-License-Identifier: Apache-2.0
package body Cuts is
   State : Unsigned_32 := 1;

   procedure Seed (S : Unsigned_32) is
   begin
      State := (if S = 0 then 1 else S);
   end Seed;

   --  xorshift32 (Marsaglia, 2003)
   function Next return Unsigned_32 is
   begin
      State := State xor Shift_Left (State, 13);
      State := State xor Shift_Right (State, 17);
      State := State xor Shift_Left (State, 5);
      return State;
   end Next;
end Cuts;
