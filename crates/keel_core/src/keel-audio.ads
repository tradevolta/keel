--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio: sound in and out, on any chip. Sound goes out as PCM
--  over I2S, frames of two 16-bit samples, left and right. It comes
--  in from a PDM microphone, one bit a clock, which the CIC filter
--  turns into 24-bit samples at a 64th of the clock. The children
--  are the signal chain, in SPARK: the CIC, A-weighting, a level
--  meter and a tone generator. The chips' drivers move the bits:
--  Keel.Audio.RP2350 with PIO, Keel.Audio.STM32G4 with its I2S.
package Keel.Audio
  with Pure, SPARK_Mode
is
   --  What the meter computes with: the CIC's output, 24 bits
   type Sample is range -2**23 .. 2**23 - 1;

   --  One channel of an I2S frame, for the speaker
   type Sample_16 is range -2**15 .. 2**15 - 1;

   --  32 bits as they cross a FIFO: 32 PDM bits, the first at the
   --  top, or one I2S frame
   type Bits_32 is mod 2**32;
   --  Words of bits or frames, as the drivers' rings hold them
   type Bits_Array is array (Natural range <>) of Bits_32;

   --  An I2S frame: left in the top half, right in the bottom, each
   --  in two's complement. Shifted out from the top, that is the
   --  order I2S sends them, most significant bit first.
   function Left_Of (F : Bits_32) return Sample_16 is
     (if F / 2**16 >= 2**15 then Sample_16 (Integer (F / 2**16) - 2**16)
      else Sample_16 (F / 2**16));

   function Right_Of (F : Bits_32) return Sample_16 is
     (if F mod 2**16 >= 2**15
      then Sample_16 (Integer (F mod 2**16) - 2**16)
      else Sample_16 (F mod 2**16));

   function Pack (Left, Right : Sample_16) return Bits_32
     with Post => Left_Of (Pack'Result) = Left
                  and then Right_Of (Pack'Result) = Right;

   --  PDM bits for each sample, and I2S bit clocks in each frame
   PDM_Ratio  : constant := 64;
   Frame_Bits : constant := 32;

   --  A sample rate: the MAX98357A takes 8 kHz to 96 kHz
   subtype Rate is Positive range 8_000 .. 96_000;

   function Bit_Clock (Fs : Rate) return Positive is (Frame_Bits * Fs);
   function PDM_Clock (Fs : Rate) return Positive is (PDM_Ratio * Fs);
end Keel.Audio;
