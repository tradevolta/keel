--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio.Tone: a struck tone that dies away, for chimes and
--  beeps. A phase accumulator steps through Keel.Audio.Tables.Sine
--  (direct digital synthesis), and an envelope loses 1 / 2**Decay of
--  itself each sample, an exponential decay with a time constant of
--  about 2**Decay samples: 2**13 at 48 kHz is 171 ms.
package Keel.Audio.Tone
  with Pure, SPARK_Mode
is
   --  A 32-bit phase: 2**32 is one cycle
   type Phase is mod 2**32;

   --  The phase step for Hz at Fs samples a second: Hz * 2**32 / Fs
   function Step_For (Hz : Positive; Fs : Rate) return Phase
     with Pre => Hz < Fs / 2;

   subtype Peak is Natural range 0 .. 32_767;
   subtype Decay_Shift is Natural range 4 .. 15;

   type Voice is private;

   function Sounding (V : Voice) return Boolean;

   procedure Silence (V : out Voice)
     with Post => not Sounding (V);

   --  Start V at Step, at amplitude Level, dying away by Decay
   procedure Strike
     (V : out Voice; Step : Phase; Level : Peak; Decay : Decay_Shift);

   --  The next sample: 0 once V has died away
   procedure Next (V : in out Voice; Y : out Sample_16);

   --  A + B, held to the range of a sample
   function Mix (A, B : Sample_16) return Sample_16
     with Post => Mix'Result =
       (if Integer (A) + Integer (B) > Integer (Sample_16'Last)
        then Sample_16'Last
        elsif Integer (A) + Integer (B) < Integer (Sample_16'First)
        then Sample_16'First
        else Sample_16 (Integer (A) + Integer (B)));
private
   --  The envelope: 2**30 is a level of 32 768
   subtype Envelope is Natural range 0 .. 2**30;

   type Voice is record
      At_Phase : Phase := 0;
      Step     : Phase := 0;
      Level    : Envelope := 0;
      Decay    : Decay_Shift := 13;
   end record;

   --  Below 2**15 the sample is 0 whatever the sine
   function Sounding (V : Voice) return Boolean is (V.Level >= 2**15);
end Keel.Audio.Tone;
