--  SPDX-License-Identifier: Apache-2.0
--  Keel.Encoder on the STM32G474: TIM2 in encoder mode 3 counts up
--  or down on every edge of channel 1 (PA0, the NUCLEO's A0) and
--  channel 2 (PA1, A1), both AF1, in 32 bits (RM0440 Rev 9,
--  30.4.18). The timer does in hardware what the RP2350's PIO
--  program does, and A leading B counts up in both. TIM2 is also
--  Keel.PWM.STM32G4's edge counter: a program uses one or the
--  other.
with Keel.GPIO;

package Keel.Encoder.STM32G4 is
   type Counter is limited private;

   function Is_Open (C : Counter) return Boolean;

   --  Take PA0 and PA1 with Bias and TIM2, and count from zero.
   --  In_Use: a pin or TIM2 has an owner.
   procedure Open
     (C : in out Counter;
      Stat : out Status;
      Bias : Keel.GPIO.Pull := Keel.GPIO.Pull_Up)
     with Pre => not Is_Open (C),
          Post => Is_Open (C) = (Stat = Ok);

   --  The count now: TIM2's counter
   function Read (C : Counter) return Count
     with Pre => Is_Open (C);
private
   type Counter is limited record
      Open : Boolean := False;
   end record;

   function Is_Open (C : Counter) return Boolean is (C.Open);
end Keel.Encoder.STM32G4;
