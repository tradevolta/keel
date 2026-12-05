IN1 : Output_Pin (B, 5);
IN2 : Output_Pin (B, 4);
STBY : Output_Pin (B, 10);
Tracer : Output_Pin (A, 9);
Speed : PWM.Output (PWM.TIM3, 1, A, 6);
Wheel : Keel.Encoder.STM32G4.Counter;

--  The runtime's 170 MHz / 20 kHz: 8500 counts
Timer_Clock : constant := 170_000_000;
Full_Level : constant := 8_500;
