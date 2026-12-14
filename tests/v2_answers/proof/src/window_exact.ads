--  SPDX-License-Identifier: Apache-2.0
--  Volume 2, Chapter 8, exercise 8: Window.Drain with a mean that
--  is proved exact. The sum of the queued temperatures is a ghost
--  function, and the postcondition says the mean is that sum over
--  the count, rounded toward zero as Ada's division does.
with Samples;  use Samples;

package Window_Exact
  with SPARK_Mode
is
   pragma Unevaluated_Use_Of_Old (Allow);

   use Samples.Rings;
   subtype LLI is Long_Long_Integer;

   type Summary is record
      Count : Natural;
      Mean  : Centi_Celsius;
   end record;

   --  The first N temperatures of M, added up
   function Sum_Of (M : Model; N : Natural) return LLI is
     (if N = 0 then 0 else Sum_Of (M, N - 1) + LLI (M.Items (N).T))
     with Ghost,
          Pre                => N <= Capacity,
          Post               =>
            Sum_Of'Result in LLI (N) * LLI (Centi_Celsius'First)
                             .. LLI (N) * LLI (Centi_Celsius'Last),
          Subprogram_Variant => (Decreases => N);

   procedure Drain (Q : in out Ring; Sum : out Summary)
     with Post =>
       Is_Empty (Q)
       and then Sum.Count = Length (Q)'Old
       and then (if Sum.Count = 0 then Sum.Mean = 0
                 else LLI (Sum.Mean)
                      = Sum_Of (Contents (Q)'Old, Sum.Count)
                        / LLI (Sum.Count));
end Window_Exact;
