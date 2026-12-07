--  SPDX-License-Identifier: Apache-2.0
--  A window of readings: take everything queued and say what the
--  temperature did, as a minimum, a mean and a maximum.
with Samples;  use Samples;

package Window
  with SPARK_Mode
is
   --  'Old under "if" and "and then" is evaluated on entry anyway
   pragma Unevaluated_Use_Of_Old (Allow);

   use Samples.Rings;

   type Summary is record
      Count : Natural;
      First : Natural;
      Min   : Centi_Celsius;
      Mean  : Centi_Celsius;
      Max   : Centi_Celsius;
   end record;

   --  Empty the queue into Sum. With no readings Count is 0 and the
   --  rest is 0; with some, every reading's temperature is between
   --  Min and Max, and Mean is too.
   procedure Drain (Q : in out Ring; Sum : out Summary)
     with Post =>
       Is_Empty (Q)
       and then Sum.Count = Length (Q)'Old
       and then (if Sum.Count = 0 then
                   Sum.Min = 0 and then Sum.Mean = 0
                   and then Sum.Max = 0
                 else
                   Sum.Min <= Sum.Mean and then Sum.Mean <= Sum.Max
                   and then
                     (for all I in 1 .. Sum.Count =>
                        Sum.Min <= Contents (Q)'Old.Items (I).T
                        and then
                          Contents (Q)'Old.Items (I).T <= Sum.Max));
end Window;
