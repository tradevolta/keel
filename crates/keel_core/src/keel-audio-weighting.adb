--  SPDX-License-Identifier: Apache-2.0
with Keel.Audio.Tables; use Keel.Audio.Tables;

package body Keel.Audio.Weighting
  with SPARK_Mode
is
   subtype Coefficient is Long_Long_Integer range -2**31 .. 2**31 - 1;

   type Biquad is record
      B0, B1, B2, A1, A2 : Coefficient;
   end record;

   Weights : constant array (Section_Index) of Biquad :=
     [(A1_B0, A1_B1, A1_B2, A1_A1, A1_A2),
      (A2_B0, A2_B1, A2_B2, A2_A1, A2_A2),
      (A3_B0, A3_B1, A3_B2, A3_A1, A3_A2)];

   procedure Reset (F : out Filter; C : Curve) is
   begin
      F := (C => C, S => [others => (others => 0)]);
   end Reset;

   --  Acc / 2**28 rounded to the nearest, then held to full scale
   function Scale (Acc : Long_Long_Integer) return Sample
     with Pre => Acc in -2**58 .. 2**58
   is
      Half : constant := 2**27;
      Q    : constant Long_Long_Integer :=
        (if Acc >= 0 then (Acc + Half) / 2**28
         else -((Half - Acc - 1) / 2**28));
   begin
      return (if Q > Long_Long_Integer (Sample'Last) then Sample'Last
              elsif Q < Long_Long_Integer (Sample'First) then Sample'First
              else Sample (Q));
   end Scale;

   --  One section, direct form I
   procedure Section_Step
     (S : in out Section; W : Biquad; X : Sample; Y : out Sample)
   is
      function L (V : Sample) return Long_Long_Integer is
        (Long_Long_Integer (V));
      Acc : constant Long_Long_Integer :=
        W.B0 * L (X) + W.B1 * L (S.X1) + W.B2 * L (S.X2)
        - W.A1 * L (S.Y1) - W.A2 * L (S.Y2);
   begin
      Y := Scale (Acc);
      S := (X1 => X, X2 => S.X1, Y1 => Y, Y2 => S.Y1);
   end Section_Step;

   procedure Step (F : in out Filter; X : Sample; Y : out Sample) is
      V : Sample := X;
      W : Sample;
   begin
      if F.C = Z then
         Y := X;
         return;
      end if;
      for I in Section_Index loop
         Section_Step (F.S (I), Weights (I), V, W);
         V := W;
      end loop;
      Y := V;
   end Step;
end Keel.Audio.Weighting;
