--  SPDX-License-Identifier: Apache-2.0
--  The PDM input program: a clock for the microphone and one bit in
--  for each of its cycles. Side-set drives CLK; IN reads DAT. A mic
--  with its select pin low (left) drives DAT while CLK is low, so
--  the program reads DAT as CLK rises; the pin's synchronizer gives
--  IN the level two system clocks before the edge. Run the machine
--  at twice the mic's clock, shifting IN left with autopush at 32:
--  the first bit of each word ends up at the top.
with Keel.PIO.Assembler;

package Keel.PIO.PDM_In_Program
  with SPARK_Mode
is
   package Asm is new Keel.PIO.Assembler (Side_Bits => 1);
   use Asm;

   Cycles_Per_Bit : constant := 2;

   Code : constant Program :=
     (Last          => 1,
      Code          =>
        [Nop (Side => 0),
         In_From (Pins, 1, Side => 1)],
      Wrap_Target   => 0,
      Wrap          => 1,
      Side_Bits     => 1,
      Side_Optional => False);
end Keel.PIO.PDM_In_Program;
