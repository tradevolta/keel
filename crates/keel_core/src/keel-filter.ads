--  SPDX-License-Identifier: Apache-2.0
--  Keel.Filter: two small filters for readings, in integers. Median3
--  throws away a single wild reading. Smoother follows what is left
--  with an exponential average, keeping eight extra bits so that it
--  has no dead band: a plain integer average stops moving when the
--  reading is within 2**Shift of it.
package Keel.Filter
  with Pure, SPARK_Mode
is
   --  Readings the filters take, with room for the arithmetic
   subtype Reading is Integer range -2**30 .. 2**30;

   --  The middle one of three
   function Median3 (A, B, C : Reading) return Reading
     with Post => Median3'Result in A | B | C
                  and then Median3'Result
                           <= Reading'Max (A, Reading'Max (B, C))
                  and then Median3'Result
                           >= Reading'Min (A, Reading'Min (B, C))
                  and then
                    (if A <= B and then B <= C then Median3'Result = B);

   --  Each step moves the average a 2**-Shift of the way to the
   --  reading: a time constant of 2**Shift samples
   subtype Shift_Count is Natural range 1 .. 8;

   type Smoother is private;

   function Value (F : Smoother) return Reading;

   --  Start at V
   function Start (V : Reading) return Smoother
     with Post => Value (Start'Result) = V;

   --  The average moves towards X and never past it
   procedure Update
     (F : in out Smoother; X : Reading; Shift : Shift_Count)
     with Post => (if Value (F)'Old <= X
                   then Value (F) >= Value (F)'Old
                        and then Value (F) <= X
                   else Value (F) <= Value (F)'Old
                        and then Value (F) >= X);
private
   --  The average times 256
   type Smoother is record
      Y : Long_Long_Integer range -2**38 .. 2**38 := 0;
   end record;

   function Value (F : Smoother) return Reading is
     (Reading ((if F.Y >= 0 then (F.Y + 128) / 256
                else -((-F.Y + 128) / 256))));
end Keel.Filter;
