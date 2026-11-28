--  SPDX-License-Identifier: Apache-2.0
--  The sound-level meter: PDM bits in, through the CIC filter and
--  A-weighting, a level every 125 ms; and the chime, out to the
--  speaker, when a level reaches the alarm's threshold.
with Keel;      use Keel;
with Dashboard;

package Meter is
   --  Open the microphone and the speaker
   procedure Start (Mic, Speaker : out Status);

   --  Take in a half of sound if one has come, and give the speaker
   --  one if it wants it. A half lasts 21.3 ms, and the ring holds
   --  two: call this at least that often, or halves are lost.
   procedure Poll;

   --  What the screen shows
   function Current return Dashboard.Readings;

   --  Levels in hundredths of a decibel: SPL is dBFS + 120 dB, the
   --  MP34DT01-M's -26 dBFS at 94 dB SPL, plus the calibration
   function Level return Integer;
   function Level_dBFS return Integer;
   procedure Set_Threshold (Centi : Integer);
   procedure Set_Calibration (Centi : Integer);
   function Calibration return Integer;
   procedure Set_A_Weighting (On : Boolean);
   procedure Reset_Max;

   --  E6 then C6, now
   procedure Chime;
   function Chiming return Boolean;

   --  Levels measured, and the time Poll spent on the last half and
   --  the most it has spent, in microseconds
   function Windows return Natural;
   function Last_Work_Us return Natural;
   function Max_Work_Us return Natural;
end Meter;
