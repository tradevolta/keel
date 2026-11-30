--  SPDX-License-Identifier: Apache-2.0
--  A synthetic source in place of the BME280 and the SHT40: a slow
--  wave, noise from a small generator, and a spike every 17th
--  sample for the median to throw out. It waits as the real ones
--  do, so the task's timing is the same.
with Keel.Time;
with Keel.Time.Jorvik;

package body Sensors is
   use type Keel.Time.Time;

   Convert : constant Keel.Time.Time_Span := 11_000;

   Seed  : Natural := 12_345;
   Tick  : Natural := 0;

   function Noise (Range_Of : Positive) return Integer is
   begin
      Seed := (Seed * 75 + 74) mod 65_537;
      return Seed mod (2 * Range_Of + 1) - Range_Of;
   end Noise;

   function Open_Count return Natural is (2);
   function Name return String is ("synthetic, no bus");
   function Recoveries return Natural is (0);

   procedure Open (Found : out Natural) is
   begin
      Found := Open_Count;
   end Open;

   procedure Read (S : in out Sample) is
      Wave : constant Integer := (abs (Tick mod 200 - 100)) * 4 - 200;
   begin
      Tick := Tick + 1;
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + Convert);
      S.Centi_C := 2_100 + Wave + Noise (6)
        + (if Tick mod 17 = 0 then 900 else 0);
      S.Centi_RH := 4_500 - Wave + Noise (20);
      S.Pascals := 101_300 + Noise (30);
      S.SHT_C := S.Centi_C + 15;
      S.SHT_RH := S.Centi_RH + 40;
      S.Good := True;
   end Read;
end Sensors;
