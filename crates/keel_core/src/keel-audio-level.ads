--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio.Level: how loud, in decibels. A meter adds up the
--  squares of a window of samples and gives their mean, the power;
--  Centi_dB turns a power into hundredths of a decibel with integer
--  arithmetic, and dBFS measures it against a full-scale sine. A
--  sound level meter's 125 ms "fast" window at 48 kHz is 6 000
--  samples. Nothing here can overflow: GNATprove checks the sums.
package Keel.Audio.Level
  with Pure, SPARK_Mode
is
   subtype Window_Length is Positive range 1 .. 2**16;

   --  The mean of the squares of 24-bit samples: at most 2**46
   subtype Power is Long_Long_Integer range 0 .. 2**46;

   --  A full-scale sine, peak 2**23: its power is 2**46 / 2
   Full_Scale : constant Power := 2**45;

   type Meter is private;

   procedure Reset (M : out Meter; Window : Window_Length)
     with Post => Window_Of (M) = Window and then Count_Of (M) = 0;

   function Window_Of (M : Meter) return Window_Length;
   --  Samples added since the last window ended
   function Count_Of (M : Meter) return Natural
     with Post => Count_Of'Result < Window_Of (M);

   --  Add X. Done: that was the window's last sample, and Mean holds
   --  the window's power; else Mean is 0.
   procedure Add
     (M : in out Meter; X : Sample; Done : out Boolean; Mean : out Power)
     with Post => Window_Of (M) = Window_Of (M'Old)
                  and then (if not Done then Mean = 0);

   --  10 log10 P in hundredths of a decibel, to within 0.02 dB; 0
   --  for P of 0 or 1. A power of 2**46 is 138.47 dB.
   subtype Centi_Bel is Integer range 0 .. 14_200;
   function Centi_dB (P : Power) return Centi_Bel;

   --  Against a full-scale sine: 0 for one, -6.02 dB for half its
   --  amplitude, -135.47 dB for the quietest power
   subtype Centi_dBFS is Integer range -14_200 .. 14_200;
   function dBFS (P : Power) return Centi_dBFS is
     (Centi_dB (P) - Centi_dB (Full_Scale));
private
   type Meter is record
      Window : Window_Length := 1;
      Count  : Natural := 0;
      --  At most Window * 2**46: under 2**62
      Sum    : Long_Long_Integer := 0;
   end record
     with Type_Invariant =>
       Meter.Count < Meter.Window
       and then Meter.Sum in 0 .. Long_Long_Integer (Meter.Count) * 2**46;

   function Window_Of (M : Meter) return Window_Length is (M.Window);
   function Count_Of (M : Meter) return Natural is (M.Count);
end Keel.Audio.Level;
