--  SPDX-License-Identifier: Apache-2.0
with Keel.Audio.Tables; use Keel.Audio.Tables;

package body Keel.Audio.Tone
  with SPARK_Mode
is
   function Step_For (Hz : Positive; Fs : Rate) return Phase is
     (Phase (Long_Long_Integer (Hz) * 2**32 / Long_Long_Integer (Fs)));

   procedure Silence (V : out Voice) is
   begin
      V := (At_Phase => 0, Step => 0, Level => 0, Decay => 13);
   end Silence;

   procedure Strike
     (V : out Voice; Step : Phase; Level : Peak; Decay : Decay_Shift) is
   begin
      V := (At_Phase => 0, Step => Step, Level => Level * 2**15,
            Decay => Decay);
   end Strike;

   procedure Next (V : in out Voice; Y : out Sample_16) is
      --  The top ten bits of the phase pick the table's entry
      Wave : constant Integer :=
        Integer (Sine (Sine_Index (V.At_Phase / 2**22)));
      Gain : constant Natural := V.Level / 2**15;
   begin
      --  |Wave| <= 32 767 and Gain <= 32 768: the product is at most
      --  2**30, and over 2**15 it fits a sample
      Y := Sample_16 (Wave * Gain / 2**15);
      V.At_Phase := V.At_Phase + V.Step;
      --  Lose Level / 2**Decay, by halving Decay times
      declare
         Loss : Envelope := V.Level;
      begin
         for K in 1 .. V.Decay loop
            pragma Loop_Invariant (Loss <= V.Level);
            Loss := Loss / 2;
         end loop;
         V.Level := V.Level - Loss;
      end;
   end Next;

   function Mix (A, B : Sample_16) return Sample_16 is
      S : constant Integer := Integer (A) + Integer (B);
   begin
      return (if S > Integer (Sample_16'Last) then Sample_16'Last
              elsif S < Integer (Sample_16'First) then Sample_16'First
              else Sample_16 (S));
   end Mix;
end Keel.Audio.Tone;
