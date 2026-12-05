--  SPDX-License-Identifier: Apache-2.0
--  A gearmotor of the 4416's kind on paper: first order, with a
--  dead band and an encoder. Its numbers are made up, not measured:
--  400 rpm at full duty, a 40 ms time constant, nothing below 8 %
--  duty. Hold stops the shaft, as a hand on the wheel does.
with Keel.Encoder;

package Model is
   No_Load : constant Long_Float := 4_000.0;
   Tau : constant Long_Float := 0.040;
   Deadband : constant Long_Float := 0.08;
   Per_Turn : constant Long_Float := 428_582.0 / 375.0;

   procedure Reset;
   --  Duty from -1.0 to 1.0, for Dt seconds
   procedure Step (Duty : Long_Float; Dt : Long_Float);
   procedure Hold (On : Boolean);

   --  Tenths of rpm, and the encoder's count
   function Speed return Long_Float;
   function Count return Keel.Encoder.Count;
end Model;
