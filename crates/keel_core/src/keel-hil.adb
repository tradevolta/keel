--  SPDX-License-Identifier: Apache-2.0
package body Keel.HIL
  with SPARK_Mode
is
   function Parse_Reply (Line : String) return Reply is
      L : constant Natural := Line'Length;
      F : constant Positive := Line'First;
      N : Value := 0;
   begin
      if L >= 3 and then Line (F .. F + 2) = "err"
        and then (L = 3 or else Line (F + 3) = ' ')
      then
         return (Kind => Err, Has_Value => False, N => 0);
      end if;
      if L < 2 or else Line (F .. F + 1) /= "ok" then
         return (Kind => None, Has_Value => False, N => 0);
      end if;
      if L = 2 then
         return (Kind => Ok, Has_Value => False, N => 0);
      end if;
      if Line (F + 2) /= ' ' or else L not in 4 .. 12 then
         return (Kind => None, Has_Value => False, N => 0);
      end if;
      for I in F + 3 .. Line'Last loop
         if Line (I) not in '0' .. '9'
           or else N > (Max_Value - 9) / 10
         then
            return (Kind => None, Has_Value => False, N => 0);
         end if;
         N := N * 10 + (Character'Pos (Line (I)) - Character'Pos ('0'));
      end loop;
      return (Kind => Ok, Has_Value => True, N => N);
   end Parse_Reply;
end Keel.HIL;
