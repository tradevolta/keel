--  The pressure in Q24.8 pascals, 1/256 Pa a count, from the
--  datasheet's 64-bit formula. Valid is False, and Q24_8 is 0,
--  where the formula would divide by zero or overflow: never
--  with a working part's calibration.
subtype Q24_8_Pa is Long_Long_Integer range 0 .. 2**32 - 1;
procedure Compensate_P
  (Cal   : Calibration;
   Fine  : Fine_Temp;
   ADC   : Raw_20;
   Q24_8 : out Q24_8_Pa;
   Valid : out Boolean)
  with Post => (if not Valid then Q24_8 = 0);
