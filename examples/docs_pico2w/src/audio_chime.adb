--  SPDX-License-Identifier: Apache-2.0
--  A chime every second on a MAX98357A I2S amplifier: BCLK on GP18,
--  LRCLK on GP19, DIN on GP20. PIO0 and a DMA ring play 48 kHz
--  stereo; the program refills each half of the ring (1 024 frames,
--  21 ms) as it goes out. clk_sys must be 150 MHz for an exact rate.
with Keel;               use type Keel.Status;
with Keel.Audio;         use Keel.Audio;
with Keel.Audio.RP2350;  use Keel.Audio.RP2350;
with Keel.Audio.Tone;    use Keel.Audio.Tone;
with Keel.Clock;         use type Keel.Clock.Frequency;
with Keel.Clock.RP2350;  use Keel.Clock.RP2350;
with Keel.DMA.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time;          use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with RP2350_SVD;         use type RP2350_SVD.Byte;
with RP2350_SVD.QMI;     use RP2350_SVD.QMI;

procedure Audio_Chime is
   Flash_Max : constant Keel.Clock.Frequency := 133_000_000;
   Target    : constant Keel.Clock.Frequency := 150_000_000;
   function Flash_Divisor return Keel.Clock.Frequency is
     (if QMI_Periph.M0_TIMING.CLKDIV = 0 then 256
      else Keel.Clock.Frequency (QMI_Periph.M0_TIMING.CLKDIV));

   Stat   : Keel.Status;
   PLL    : Keel.Clock.PLL_Config;
   Found  : Boolean;
   Bell   : Voice;
   Frames : Frame_Half;
   Y      : Sample_16;
   Whole  : Boolean;
   Due    : Time;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Clock.Solve (PLL_SYS, Crystal, Target, False, PLL, Found);
   if Found and then Target / Flash_Divisor <= Flash_Max then
      Run_From_PLL (PLL, Stat);
   end if;
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.DMA.RP2350.Enable;

   Open_Speaker (Clock => 18, Data => 20, Stat => Stat);
   Keel.Trace.Put_Line (Speaker_Name & ": " & Stat'Image);
   Silence (Bell);

   Due := Keel.Time.Bare.Clock;
   loop
      if Keel.Time.Bare.Clock >= Due then   --  strike an A, 880 Hz
         Strike (Bell, Step_For (880, Sample_Rate), Level => 12_000,
                 Decay => 13);
         Due := Due + Milliseconds (1_000);
      end if;
      if Wants then
         for I in Frames'Range loop
            Next (Bell, Y);
            Frames (I) := Pack (Left => Y, Right => Y);
         end loop;
         Play (Frames, Whole);
      end if;
   end loop;
end Audio_Chime;
