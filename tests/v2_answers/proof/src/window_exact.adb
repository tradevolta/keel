--  SPDX-License-Identifier: Apache-2.0
package body Window_Exact
  with SPARK_Mode
is
   pragma Unevaluated_Use_Of_Old (Allow);

   procedure Drain (Q : in out Ring; Sum : out Summary) is
      N     : constant Natural := Length (Q);
      Total : LLI := 0;
      E     : Sample;
   begin
      for I in 1 .. N loop
         pragma Loop_Invariant (Length (Q) = N - (I - 1));
         pragma Loop_Invariant
           (for all J in 1 .. Length (Q) =>
              Contents (Q).Items (J)
              = Contents (Q)'Loop_Entry.Items (J + (I - 1)));
         --  The one new fact: Total is the ghost sum so far
         pragma Loop_Invariant
           (Total = Sum_Of (Contents (Q)'Loop_Entry, I - 1));
         Pop (Q, E);
         Total := Total + LLI (E.T);
      end loop;
      if N = 0 then
         Sum := (Count => 0, Mean => 0);
      else
         Sum := (Count => N, Mean => Centi_Celsius (Total / LLI (N)));
      end if;
   end Drain;
end Window_Exact;
