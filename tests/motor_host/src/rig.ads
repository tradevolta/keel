--  SPDX-License-Identifier: Apache-2.0
--  What the host's Motor_IO touches instead of pins
with Keel.Encoder;
with Keel.GPIO; use Keel.GPIO;

package Rig is
   type Bridge_Pins is record
      IN1, IN2, STBY : Level := Low;
   end record;

   Pin_State : Bridge_Pins;
   PWM_Level : Natural := 0;
   Encoder_Count : Keel.Encoder.Count := 0;
   Encoder_Works : Boolean := True;
   Probe_High : Boolean := False;
end Rig;
