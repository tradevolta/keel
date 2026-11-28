--  SPDX-License-Identifier: Apache-2.0
--  The sound-level meter's screen: what it shows. It has the names
--  Chapter 16's Display bodies use (Readings, Painter, MHz_Image),
--  so they draw it unchanged; Dashboard.Painter lays it out.
package Dashboard is
   subtype Per_Mille is Natural range 0 .. 1_000;

   --  The dial: 30 dB at the left, 110 dB at the right
   Dial_Bottom : constant := 3_000;
   Dial_Top    : constant := 11_000;

   History_Length : constant := 48;
   type History is array (1 .. History_Length) of Per_Mille;

   --  Settling: the first half second, while the microphone wakes
   --  and the filters fill. Quiet: below -120 dBFS, so no microphone
   type Mode is (Settling, Listening, Chiming, Quiet);

   type Readings is record
      --  Levels in hundredths of a decibel: the last 125 ms, the
      --  most since "meter max", and the alarm's threshold
      Level     : Integer := 0;
      Max       : Integer := 0;
      Threshold : Integer := 8_000;
      A_Weighted : Boolean := True;
      State     : Mode := Settling;
      --  The dial's needle, eased towards the level, and the last
      --  48 levels on the dial's scale, oldest first: six seconds
      Needle    : Per_Mille := 0;
      Past      : History := [others => 0];
      Chimes    : Natural := 0;
   end record;

   --  Where Centi falls on the dial, held to its ends
   function Dial_Of (Centi : Integer) return Per_Mille is
     (if Centi <= Dial_Bottom then 0
      elsif Centi >= Dial_Top then 1_000
      else (Centi - Dial_Bottom) * 1_000 / (Dial_Top - Dial_Bottom));

   --  A quarter of the way from Now to Target, at least one step
   function Ease (Now, Target : Per_Mille) return Per_Mille is
     (if Now < Target then Now + Natural'Max (1, (Target - Now) / 4)
      elsif Now > Target then Now - Natural'Max (1, (Now - Target) / 4)
      else Now);

   --  A new level: into the history, and the needle eased to it
   procedure Record_Level (R : in out Readings; Centi : Integer);

   --  "63.4", "-5.0": hundredths shown to one place, rounded
   function dB_Image (Centi : Integer) return String;
   --  "25.000 MHz", for the bus rate
   function MHz_Image (Hz : Natural) return String;
end Dashboard;
