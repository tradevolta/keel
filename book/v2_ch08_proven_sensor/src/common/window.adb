--  SPDX-License-Identifier: Apache-2.0
package body Window
  with SPARK_Mode
is
   pragma Unevaluated_Use_Of_Old (Allow);

   subtype LLI is Long_Long_Integer;

   procedure Drain (Q : in out Ring; Sum : out Summary) is
      N     : constant Natural := Length (Q);
      Total : LLI := 0;
      Lo    : Centi_Celsius := Centi_Celsius'Last;
      Hi    : Centi_Celsius := Centi_Celsius'First;
      First : Natural := 0;
      E     : Sample;
   begin
      for I in 1 .. N loop
         pragma Loop_Invariant (Length (Q) = N - (I - 1));
         pragma Loop_Invariant
           (Total in LLI (I - 1) * LLI (Lo) .. LLI (I - 1) * LLI (Hi));
         pragma Loop_Invariant (I = 1 or else Lo <= Hi);
         --  What is left is what was there, minus the first I - 1
         pragma Loop_Invariant
           (for all J in 1 .. Length (Q) =>
              Contents (Q).Items (J)
              = Contents (Q)'Loop_Entry.Items (J + (I - 1)));
         pragma Loop_Invariant
           (for all J in 1 .. I - 1 =>
              Lo <= Contents (Q)'Loop_Entry.Items (J).T
              and then Contents (Q)'Loop_Entry.Items (J).T <= Hi);
         Pop (Q, E);
         if I = 1 then
            First := E.At_Ms;
            Lo := E.T;
            Hi := E.T;
         else
            Lo := Centi_Celsius'Min (Lo, E.T);
            Hi := Centi_Celsius'Max (Hi, E.T);
         end if;
         Total := Total + LLI (E.T);
      end loop;
      if N = 0 then
         Sum := (Count => 0, First => 0, Min => 0, Mean => 0, Max => 0);
      else
         Sum := (Count => N,
                 First => First,
                 Min   => Lo,
                 Mean  => Centi_Celsius (Total / LLI (N)),
                 Max   => Hi);
      end if;
   end Drain;
end Window;
