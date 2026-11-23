procedure Compensate_T
  (Cal  : Calibration;
   ADC  : Raw_20;
   T    : out Centi_Celsius;
   Fine : out Fine_Temp)
is
   --  var1 = (((adc_T >> 3) - (dig_T1 << 1)) * dig_T2) >> 11
   E    : constant S64 := S64 (ADC / 8) - 2 * S64 (Cal.T1);
   --  var2 = ((((adc_T >> 4) - dig_T1) ** 2 >> 12) * dig_T3) >> 14
   D    : constant S64 := S64 (ADC / 16) - S64 (Cal.T1);
   Var1 : S64;
   Sq   : S64;
   Var2 : S64;
begin
   Lemma_Mul (E, S64 (Cal.T2), 2**17, 2**15);
   Lemma_Div (E * S64 (Cal.T2), 2**32, 2**11);
   Var1 := Shr (E * S64 (Cal.T2), 2**11);
   pragma Assert (Var1 in -2**21 - 1 .. 2**21);
   Lemma_Mul (D, D, 2**16, 2**16);
   Lemma_Div (D * D, 2**32, 2**12);
   Sq := Shr (D * D, 2**12);
   pragma Assert (Sq in -2**20 - 1 .. 2**20);
   Lemma_Mul (Sq, S64 (Cal.T3), 2**21, 2**15);
   Lemma_Div (Sq * S64 (Cal.T3), 2**36, 2**14);
   Var2 := Shr (Sq * S64 (Cal.T3), 2**14);
   pragma Assert (Var2 in -2**22 - 1 .. 2**22);
   Fine := Integer (Var1 + Var2);
   Lemma_Div (S64 (Fine) * 5 + 128, 2**26, 2**8);
   T := Integer (Shr (S64 (Fine) * 5 + 128, 2**8));
end Compensate_T;
