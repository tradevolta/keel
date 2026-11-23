--  Calibration (8.5.1). The current register counts in steps of
--  Current_LSB, chosen by the application; the calibration value
--  is trunc (0.04096 / (Current_LSB * R_shunt)), here with the LSB
--  in microamperes and the shunt in milliohms. Bit 0 can't be set
--  (8.6.4.1, Figure 27), so the value is even.
subtype LSB_Microamps is Positive range 1 .. 1_000;
function Calibration_For
  (LSB : LSB_Microamps; Milliohms : Shunt_Milliohms) return Word
is (Integer'Min (40_960_000 / (LSB * Milliohms), 16#FFFE#) / 2 * 2);
