--  SPDX-License-Identifier: Apache-2.0
--  The audio on the Pico 2 W. Adafruit's PDM MEMS microphone board
--  (MP34DT01-M): 3V to 3V3(OUT) (pin 36), GND to GND, CLK to GP21
--  (pin 27), DAT to GP22 (pin 29), SEL to GND (left). Adafruit's
--  MAX98357A I2S amplifier board: Vin to VBUS (pin 40), GND to GND,
--  BCLK to GP18 (pin 24), LRC to GP19 (pin 25), DIN to GP20 (pin
--  26); SD and GAIN unconnected, the speaker on its terminals.
with Keel.Audio.RP2350;

package body Audio_Port is
   package Driver renames Keel.Audio.RP2350;

   procedure Open (Mic, Speaker : out Status) is
   begin
      Driver.Open_Microphone (Clock => 21, Data => 22, Stat => Mic);
      Driver.Open_Speaker (Clock => 18, Data => 20, Stat => Speaker);
   end Open;

   function Microphone_Open return Boolean renames Driver.Microphone_Open;
   function Speaker_Open return Boolean renames Driver.Speaker_Open;
   function Sample_Rate return Rate is (Driver.Sample_Rate);

   function Heard return Boolean renames Driver.Heard;

   procedure Listen (Bits : out PDM_Half; Whole : out Boolean)
     renames Driver.Listen;

   function Wants return Boolean renames Driver.Wants;

   procedure Play (Frames : Frame_Half; Whole : out Boolean)
     renames Driver.Play;

   function Microphone_Lost return Natural renames Driver.Microphone_Lost;
   function Microphone_Halves return Natural
     renames Driver.Microphone_Halves;
   function Speaker_Lost return Natural renames Driver.Speaker_Lost;
   function Speaker_Halves return Natural renames Driver.Speaker_Halves;
   function Microphone_Name return String renames Driver.Microphone_Name;
   function Speaker_Name return String renames Driver.Speaker_Name;
end Audio_Port;
