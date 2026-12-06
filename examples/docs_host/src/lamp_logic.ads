--  SPDX-License-Identifier: Apache-2.0
--  Application logic written against a signature, not a chip: a lamp
--  that flashes Count times. Instantiate it with Keel.GPIO.RP2350,
--  Keel.GPIO.STM32G4 or, for a test, Keel.GPIO.Fake.
with Keel.GPIO;
with Keel.GPIO.Output_Signature;

generic
   with package Pins is new Keel.GPIO.Output_Signature (<>);
   with procedure Pause;   --  half a flash: a delay on a board
package Lamp_Logic is
   procedure Flash (Lamp : in out Pins.Pin; Count : Natural);
end Lamp_Logic;
