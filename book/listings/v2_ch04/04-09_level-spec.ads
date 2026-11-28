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
