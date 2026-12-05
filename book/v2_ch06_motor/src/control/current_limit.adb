--  SPDX-License-Identifier: Apache-2.0
package body Current_Limit
  with SPARK_Mode
is
   procedure Next
     (S : in out State; Now : Milliamps;
      Full : Full_Scale; Limit, Trip_At : Positive)
   is
      A : constant Natural := abs Now;
   begin
      if A >= Trip_At then
         S.Over := Natural'Min (S.Over + 1, Trip_Readings);
      else
         S.Over := 0;
      end if;
      if S.Over = Trip_Readings then
         S.Trip := True;
      end if;
      if S.Trip then
         S.Max := 0;
      elsif A > Limit then
         S.Max := S.Max - S.Max / 4;
      else
         S.Max :=
           Natural'Min (Full, S.Max + Positive'Max (1, Full / 50));
      end if;
   end Next;
end Current_Limit;
