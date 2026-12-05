--  SPDX-License-Identifier: Apache-2.0
with STM32G4_SVD; use STM32G4_SVD;
with STM32G4_SVD.RCC; use STM32G4_SVD.RCC;
with STM32G4_SVD.Timer_Fields; use STM32G4_SVD.Timer_Fields;
with Keel.GPIO.STM32G4; use Keel.GPIO.STM32G4;

package body Keel.Encoder.STM32G4 is
   --  TIM2_CH1 and TIM2_CH2 on PA0 and PA1: AF1 in the datasheet
   --  DS12288's alternate function table
   TIM2_AF : constant Alternate_Function := 1;

   procedure Open
     (C : in out Counter;
      Stat : out Status;
      Bias : Keel.GPIO.Pull := Keel.GPIO.Pull_Up)
   is
   begin
      if RCC_Periph.RCC_APB1ENR1.TIM2EN = B_0x1 then
         Stat := In_Use;
         return;
      end if;
      Reserve (A, 0, TIM2_AF, Stat, Bias);
      if Stat = Ok then
         Reserve (A, 1, TIM2_AF, Stat, Bias);
      end if;
      if Stat /= Ok then
         return;
      end if;
      RCC_Periph.RCC_APB1ENR1.TIM2EN := B_0x1;
      --  The clock starts two cycles after its enable bit is set
      --  (RM0440 Rev 9, 7.2.17): read the bit back first
      declare
         Back : constant RCC_APB1ENR1_Register :=
           RCC_Periph.RCC_APB1ENR1
           with Unreferenced;
      begin
         null;
      end;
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
      C.Open := True;
   end Open;

   function Read (C : Counter) return Count is
      pragma Unreferenced (C);
   begin
      return Count (TIM2.CNT);
   end Read;
end Keel.Encoder.STM32G4;
