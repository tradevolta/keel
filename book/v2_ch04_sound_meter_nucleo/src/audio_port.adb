--  SPDX-License-Identifier: Apache-2.0
--  The audio on the NUCLEO-G474RE. The microphone board: 3V to 3V3
--  (CN6 pin 4), GND to GND, CLK to PB13 (CN10 pin 30), DAT to PB15
--  (CN10 pin 26), SEL to GND. The amplifier board: Vin to 5V (CN6
--  pin 5), GND to GND, BCLK to PC10 (CN7 pin 1), LRC to PA4 (CN7
--  pin 32), DIN to PC12 (CN7 pin 3). Both run at 47 832 Hz, not 48.
with Keel.Audio.STM32G4;

package body Audio_Port is
   package Driver renames Keel.Audio.STM32G4;

   procedure Open (Mic, Speaker : out Status) is
   begin
      Driver.Open_Microphone (Mic);
      Driver.Open_Speaker (Speaker);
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
