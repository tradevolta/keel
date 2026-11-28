--  SPDX-License-Identifier: Apache-2.0
--  The microphone and the speaker, as the meter sees them: halves of
--  sound in and out. Each board's body has the wiring and the driver.
with Keel;       use Keel;
with Keel.Audio; use Keel.Audio;

package Audio_Port is
   Half_Samples : constant := 1_024;

   --  A half of PDM bits, 64 a sample, the first at the top
   subtype PDM_Half is Bits_Array (0 .. 2 * Half_Samples - 1);
   --  A half of frames, left and right packed
   subtype Frame_Half is Bits_Array (0 .. Half_Samples - 1);

   --  Start both; each says how it went
   procedure Open (Mic, Speaker : out Status);
   function Microphone_Open return Boolean;
   function Speaker_Open return Boolean;

   --  The rate both run at, to the nearest hertz
   function Sample_Rate return Rate;

   function Heard return Boolean
     with Pre => Microphone_Open;
   procedure Listen (Bits : out PDM_Half; Whole : out Boolean)
     with Pre => Microphone_Open and then Heard;

   function Wants return Boolean
     with Pre => Speaker_Open;
   procedure Play (Frames : Frame_Half; Whole : out Boolean)
     with Pre => Speaker_Open and then Wants;

   --  Halves missed or torn, and halves taken or given, since Open
   function Microphone_Lost return Natural;
   function Microphone_Halves return Natural;
   function Speaker_Lost return Natural;
   function Speaker_Halves return Natural;

   function Microphone_Name return String;
   function Speaker_Name return String;
end Audio_Port;
