--  Acc / 2**28 rounded to the nearest, held to full scale, and
--  what the rounding lost (nothing, if it was held)
procedure Scale
  (Acc : Long_Long_Integer; Y : out Sample; E : out Residue)
  with Pre => Acc in -2**58 .. 2**58
is
   Half : constant := 2**27;
   Lost : constant Residue := (Acc + Half) mod 2**28 - Half;
   Q : constant Long_Long_Integer := (Acc - Lost) / 2**28;
begin
   if Q > Long_Long_Integer (Sample'Last) then
      Y := Sample'Last;
      E := 0;
   elsif Q < Long_Long_Integer (Sample'First) then
      Y := Sample'First;
      E := 0;
   else
      Y := Sample (Q);
      E := Lost;
   end if;
end Scale;

--  One section, direct form I. Without the carried residue, its
--  poles so near z = 1 would let rounding hold the output at a
--  constant up to 2**16 with no input: a dead band.
procedure Section_Step
  (S : in out Section; W : Biquad; X : Sample; Y : out Sample)
is
   function L (V : Sample) return Long_Long_Integer is
     (Long_Long_Integer (V));
   Acc : constant Long_Long_Integer :=
     W.B0 * L (X) + W.B1 * L (S.X1) + W.B2 * L (S.X2)
     - W.A1 * L (S.Y1) - W.A2 * L (S.Y2) + S.E;
   E : Residue;
begin
   Scale (Acc, Y, E);
   S := (X1 => X, X2 => S.X1, Y1 => Y, Y2 => S.Y1, E => E);
end Section_Step;
