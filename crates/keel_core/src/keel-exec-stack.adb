--  SPDX-License-Identifier: Apache-2.0
package body Keel.Exec.Stack
  with SPARK_Mode
is
   use type Interfaces.Unsigned_32;

   procedure Paint (Stack : in out Words; Count : Natural) is
   begin
      for I in Stack'First .. Stack'First + Count - 1 loop
         Stack (I) := Pattern;
         pragma Loop_Invariant
           (for all J in Stack'First .. I => Stack (J) = Pattern);
         pragma Loop_Invariant
           (for all J in I + 1 .. Stack'Last
            => Stack (J) = Stack'Loop_Entry (J));
      end loop;
   end Paint;

   function Untouched (Stack : Words) return Natural is
      N : Natural := 0;
   begin
      while N < Stack'Length and then Stack (Stack'First + N) = Pattern
      loop
         pragma Loop_Invariant (N < Stack'Length);
         pragma Loop_Invariant
           (for all I in Stack'First .. Stack'First + N - 1
            => Stack (I) = Pattern);
         pragma Loop_Variant (Increases => N);
         N := N + 1;
      end loop;
      return N;
   end Untouched;

   function Used_Bytes (Stack : Words) return Natural is
     ((Stack'Length - Untouched (Stack)) * 4);
end Keel.Exec.Stack;
