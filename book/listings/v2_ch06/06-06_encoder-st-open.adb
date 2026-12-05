--  Both channels as inputs from their own pins, not inverted
--  (CC1P = CC2P = 0, Table 296), and encoder mode 3
TIM2.CR1 := (CEN => False, ARPE => False);
TIM2.CCMR1 := (First => (CCS => Input_TI1, others => <>),
               Second => (CCS => Input_TI1, others => <>));
TIM2.CCER := (CC => [others => (CCE => False, CCP => False)]);
TIM2.SMCR := (SMS => Encoder_3, TS => ITR0);
TIM2.PSC := 0;
TIM2.ARR := 16#FFFF_FFFF#;
TIM2.EGR := (UG => True);
TIM2.CNT := 0;
TIM2.CR1 := (CEN => True, ARPE => False);
