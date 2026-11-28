--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio.Weighting: the ear's sensitivity, roughly, as a
--  filter. A-weighting is IEC 61672-1's curve: down 19 dB at 100 Hz,
--  0 dB at 1 kHz, up 1.3 dB at 2.5 kHz. Z is no weighting at all.
--  The A filter is three biquads at 48 kHz, from
--  tools/audio-tables, with coefficients times 2**28 and a 64-bit
--  sum; each section saturates at full scale, and carries what it
--  rounded off into its next sum (error feedback).
package Keel.Audio.Weighting
  with Pure, SPARK_Mode
is
   type Curve is (A, Z);

   type Filter is private;

   procedure Reset (F : out Filter; C : Curve)
     with Post => Curve_Of (F) = C;

   function Curve_Of (F : Filter) return Curve;

   --  One sample in, one out
   procedure Step (F : in out Filter; X : Sample; Y : out Sample)
     with Post => Curve_Of (F) = Curve_Of (F'Old);
private
   --  What a section's last sum lost to rounding, in 2**-28 steps
   subtype Residue is Long_Long_Integer range -2**27 .. 2**27 - 1;

   --  A section's last two inputs and outputs
   type Section is record
      X1, X2, Y1, Y2 : Sample := 0;
      E              : Residue := 0;
   end record;

   type Section_Index is range 1 .. 3;
   type Sections is array (Section_Index) of Section;

   type Filter is record
      C : Curve := A;
      S : Sections := [others => (others => <>)];
   end record;

   function Curve_Of (F : Filter) return Curve is (F.C);
end Keel.Audio.Weighting;
