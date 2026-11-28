--  CIC, weighting and level, for a half's 1 024 samples
procedure Take_In is
   Whole : Boolean;
   Y, Z : Sample;
   Done : Boolean;
   Mean : Power;
begin
   Listen (Bits, Whole);
   for I in Natural range 0 .. Half_Samples - 1 loop
      CIC.Decimate (Decimator, Bits (2 * I), Bits (2 * I + 1), Y);
      Step (Weights, Y, Z);
      Add (Meter_1, Z, Done, Mean);
      if Done then
         New_Window (Mean);
      end if;
   end loop;
end Take_In;
