--  SPDX-License-Identifier: Apache-2.0
with Ada.Numerics.Elementary_Functions;

package body Timing is
   function Response (S : Job_Set; I : Positive) return Natural is
      R : Natural := S (I).Cost + S (I).Blocking;
      Next : Natural;
   begin
      loop
         Next := S (I).Cost + S (I).Blocking;
         for J in S'First .. I - 1 loop
            Next := Next
              + (R + S (J).Period - 1) / S (J).Period * S (J).Cost;
         end loop;
         if Next > S (I).Deadline then
            return 0;
         elsif Next = R then
            return R;
         end if;
         R := Next;
      end loop;
   end Response;

   function Load (S : Job_Set) return Natural is
      Sum : Long_Float := 0.0;
   begin
      for J of S loop
         Sum := Sum + Long_Float (J.Cost) / Long_Float (J.Period);
      end loop;
      return Natural (Sum * 1000.0);
   end Load;

   function Bound (N : Positive) return Natural is
      use Ada.Numerics.Elementary_Functions;
      F : constant Float := Float (N);
   begin
      return Natural (Float'Floor (F * (2.0 ** (1.0 / F) - 1.0) * 1000.0));
   end Bound;
end Timing;
