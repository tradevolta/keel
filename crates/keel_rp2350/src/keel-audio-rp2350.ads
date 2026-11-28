--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio on the RP2350: a speaker on I2S and a microphone on
--  PDM, each a state machine of PIO0 that a DMA channel keeps fed,
--  going round a ring of two halves for ever (Keel.DMA.Ping_Pong).
--  Both run at 48 kHz from a 150 MHz clk_sys, exactly: the speaker's
--  machine at 3.072 MHz, two cycles for each of 32 bits a frame, and
--  the microphone's at 6.144 MHz, two cycles for each PDM bit. A
--  half is 1 024 samples, 21.3 ms: the program has that long to take
--  each half of sound in, and to give each half of sound out.
with Keel.GPIO.RP2350;  use type Keel.GPIO.RP2350.Pin_Id;

package Keel.Audio.RP2350 is
   subtype Pin_Id is Keel.GPIO.RP2350.Pin_Id;

   Sample_Rate  : constant := 48_000;
   Half_Samples : constant := 1_024;

   --  A half of PDM: 64 bits a sample, 32 a word
   type PDM_Half is array (0 .. Half_Samples * 2 - 1) of Bits_32;
   --  A half of I2S frames, left and right packed
   type Frame_Half is array (0 .. Half_Samples - 1) of Bits_32;

   --  The microphone: CLK on Clock, DAT on Data. State machine 1 of
   --  PIO0 and DMA channel 6. Not_Supported: clk_sys can't make the
   --  rate exactly. In_Use: a pin, the machine or the channel has
   --  another owner.
   procedure Open_Microphone (Clock, Data : Pin_Id; Stat : out Status)
     with Post => (if Stat = Ok then Microphone_Open);
   function Microphone_Open return Boolean;

   --  A half has come in that the program hasn't taken
   function Heard return Boolean
     with Pre => Microphone_Open;

   --  Copy the oldest half not yet taken into Bits, skipping halves
   --  the program was too late for. Whole: the DMA was on the other
   --  half while it was copied; if not, Bits is torn, and counts as
   --  lost.
   procedure Listen (Bits : out PDM_Half; Whole : out Boolean)
     with Pre => Microphone_Open and then Heard;

   --  Halves missed or torn, and halves taken, since Open
   function Microphone_Lost return Natural;
   function Microphone_Halves return Natural;

   --  The speaker: BCLK on Clock, LRCLK on Clock + 1, DIN on Data.
   --  State machine 0 of PIO0 and DMA channel 7. It plays silence
   --  until it is given frames, and goes on playing whatever the
   --  ring holds: the MAX98357A must never see LRCLK stop while BCLK
   --  runs.
   procedure Open_Speaker (Clock, Data : Pin_Id; Stat : out Status)
     with Post => (if Stat = Ok then Speaker_Open);
   function Speaker_Open return Boolean;

   --  A half has gone out that the program hasn't refilled
   function Wants return Boolean
     with Pre => Speaker_Open;

   --  Put Frames in the oldest half that has gone out. Whole: it was
   --  all written before the DMA came back to it.
   procedure Play (Frames : Frame_Half; Whole : out Boolean)
     with Pre => Speaker_Open and then Wants;

   function Speaker_Lost return Natural;
   function Speaker_Halves return Natural;

   --  "PDM 3.072 MHz on GP21/GP22, PIO0 SM1, DMA 6"
   function Microphone_Name return String;
   --  "I2S 48000 Hz on GP18/GP19/GP20, PIO0 SM0, DMA 7"
   function Speaker_Name return String;
end Keel.Audio.RP2350;
