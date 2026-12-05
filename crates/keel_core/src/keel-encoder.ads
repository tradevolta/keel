--  SPDX-License-Identifier: Apache-2.0
--  Keel.Encoder: a quadrature encoder's count as a movement and a
--  speed. A counter in hardware (a PIO program on the RP2350, a
--  timer in encoder mode on the STM32G4) counts every edge of A and
--  B, up one way and down the other, in 32 bits that wrap. Read
--  once a period, it says how far the shaft has moved. A ring of
--  the last readings gives the speed over a window of periods: a
--  longer window measures the speed more finely and follows it
--  more slowly.
package Keel.Encoder
  with Pure, SPARK_Mode
is
   type Count is mod 2**32;

   subtype Movement is Long_Long_Integer range -2**31 .. 2**31 - 1;

   --  From Old to Now, signed: right while the shaft moves fewer
   --  than 2**31 counts between two readings
   function Moved (Old, Now : Count) return Movement
     with Post => Old + Count (Moved'Result mod 2**32) = Now;

   Max_Window : constant := 64;
   subtype Window_Length is Positive range 1 .. Max_Window;

   --  The last Length readings
   type Window (Length : Window_Length) is private;

   function Oldest (W : Window) return Count;
   function Newest (W : Window) return Count;

   --  A shaft that has stood at Now for the whole window
   function Start (Length : Window_Length; Now : Count) return Window
     with Post => Start'Result.Length = Length
                  and then Oldest (Start'Result) = Now
                  and then Newest (Start'Result) = Now;

   --  Add this period's reading; Over is the movement since the
   --  reading Length periods ago
   procedure Push (W : in out Window; Now : Count; Over : out Movement)
     with Post => Over = Moved (Oldest (W'Old), Now)
                  and then Newest (W) = Now;

   --  Counts per turn of the output shaft, as a fraction, so that
   --  a gearbox's ratio stays exact
   type Per_Turn is record
      Num : Positive range 1 .. 2**24;
      Den : Positive range 1 .. 2**12;
   end record;

   --  A speed: turns a minute, times ten
   subtype Deci_RPM is Long_Long_Integer;
   subtype Window_Movement is Movement range -2**18 .. 2**18;
   subtype Window_Us is Positive range 1 .. 1_000_000;

   --  M counts in T microseconds: M / (Num / Den) turns in T us,
   --  times 60 s and ten, to the nearest, halves away from zero
   function Speed (M : Window_Movement; T : Window_Us; P : Per_Turn)
     return Deci_RPM
   is (if M >= 0
       then (M * 600_000_000 * Long_Long_Integer (P.Den)
             + Long_Long_Integer (T) * Long_Long_Integer (P.Num) / 2)
            / (Long_Long_Integer (T) * Long_Long_Integer (P.Num))
       else -(((-M) * 600_000_000 * Long_Long_Integer (P.Den)
               + Long_Long_Integer (T) * Long_Long_Integer (P.Num) / 2)
              / (Long_Long_Integer (T) * Long_Long_Integer (P.Num))));
private
   type Ring is array (Natural range <>) of Count;

   type Window (Length : Window_Length) is record
      Seen : Ring (1 .. Length) := [others => 0];
      Next : Positive := 1;
      Last : Count := 0;
   end record
     with Dynamic_Predicate => Window.Next <= Window.Length;

   function Oldest (W : Window) return Count is (W.Seen (W.Next));
   function Newest (W : Window) return Count is (W.Last);
end Keel.Encoder;
