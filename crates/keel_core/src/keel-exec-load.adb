--  SPDX-License-Identifier: Apache-2.0
package body Keel.Exec.Load
  with SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   function Share (Busy : Span; Elapsed : Span) return Per_Mille is
     (if Busy >= Elapsed then 1_000
      else Per_Mille
        (Long_Long_Integer (Busy) * 1_000
         / Long_Long_Integer (Elapsed)));

   procedure Look
     (M          : in out Meter;
      Busy_Total : Span;
      Now        : Keel.Time.Time)
   is
      Elapsed : constant Keel.Time.Time_Span := Now - M.Last_At;
   begin
      if Elapsed > 0 then
         declare
            Now_Share : constant Per_Mille :=
              Share (Busy_Total - M.Last_Busy, Elapsed);
         begin
            M.Peak := Per_Mille'Max (M.Peak, Now_Share);
            M.Current := Now_Share;
         end;
      end if;
      M.Last_Busy := Busy_Total;
      M.Last_At := Now;
   end Look;
end Keel.Exec.Load;
