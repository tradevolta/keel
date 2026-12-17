--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.TB6612 (experimental): Toshiba's TB6612FNG dual
--  H-bridge for DC motors, the parts that need no pins, after
--  nanoFramework's Iot.Device.DCMotor. The modes, the pin table and
--  the interlocks are Keel.Drivers.TB6612's, proved there.
with Keel.Drivers.TB6612;

package Keel.Device.TB6612
  with Pure, SPARK_Mode
is
   subtype Mode is Keel.Drivers.TB6612.Mode;

   --  A speed in percent of full: plus is clockwise
   subtype Speed is Integer range -100 .. 100;

   --  Speed as a command in steps of Full, the PWM level for 100 %
   function Command_For (S : Speed; Full : Positive) return Integer is
     (S * Full / 100)
     with Pre => Full <= 2**16;
end Keel.Device.TB6612;
