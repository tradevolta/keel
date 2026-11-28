--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio on the STM32G474: a microphone on I2S2 and a speaker
--  on I2S3, both masters, each with a DMA1 channel going round a
--  ring of two halves for ever (circular, an interrupt at each
--  half; Keel.DMA.Ping_Pong). I2S2 receives the PDM bits as 16-bit
--  halves of a frame; I2S3 sends left and right 16-bit samples.
--  From a 150 MHz SYSCLK neither can make 48 kHz exactly: both run
--  at 150 MHz / 3 136 = 47 831.6 Hz, 0.35 % slow.
--  Pins: CK PB13, SD PB15 (mic); CK PC10, WS PA4, SD PC12 (speaker).
package Keel.Audio.STM32G4 is
   Half_Samples : constant := 1_024;

   type PDM_Half is array (0 .. Half_Samples * 2 - 1) of Bits_32;
   type Frame_Half is array (0 .. Half_Samples - 1) of Bits_32;

   --  The sample rate both run at, to the nearest hertz: 47 832 at
   --  150 MHz
   function Sample_Rate return Natural;

   --  The microphone: I2S2 and DMA1 channel 5. Not_Supported: SYSCLK
   --  can't make a PDM clock of 1 to 3.25 MHz. In_Use: a pin or the
   --  channel has another owner.
   procedure Open_Microphone (Stat : out Status)
     with Post => (if Stat = Ok then Microphone_Open);
   function Microphone_Open return Boolean;

   function Heard return Boolean
     with Pre => Microphone_Open;
   procedure Listen (Bits : out PDM_Half; Whole : out Boolean)
     with Pre => Microphone_Open and then Heard;
   function Microphone_Lost return Natural;
   function Microphone_Halves return Natural;

   --  The speaker: I2S3 and DMA1 channel 6. It plays silence until
   --  it is given frames.
   procedure Open_Speaker (Stat : out Status)
     with Post => (if Stat = Ok then Speaker_Open);
   function Speaker_Open return Boolean;

   function Wants return Boolean
     with Pre => Speaker_Open;
   procedure Play (Frames : Frame_Half; Whole : out Boolean)
     with Pre => Speaker_Open and then Wants;
   function Speaker_Lost return Natural;
   function Speaker_Halves return Natural;

   --  "PDM 3.061 MHz on PB13/PB15, I2S2, DMA 5"
   function Microphone_Name return String;
   --  "I2S 47832 Hz on PC10/PA4/PC12, I2S3, DMA 6"
   function Speaker_Name return String;
end Keel.Audio.STM32G4;
