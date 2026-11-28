--  SPDX-License-Identifier: Apache-2.0
--  The I2S output program: a frame of 32 bit clocks, 16 for the left
--  sample and 16 for the right, both from one 32-bit word. Side-set
--  drives two pins, BCLK (bit 0) and LRCLK (bit 1); OUT drives the
--  data pin. Each bit is two cycles: the data changes as BCLK falls,
--  and the receiver reads it as BCLK rises. LRCLK changes with the
--  last bit of a sample, one bit clock before the next sample's top
--  bit, as I2S asks. Run the machine at 2 * 32 cycles a frame,
--  shifting OUT left with autopull at 32, and start it at Entry.
with Keel.PIO.Assembler;

package Keel.PIO.I2S_Out_Program
  with SPARK_Mode
is
   package Asm is new Keel.PIO.Assembler (Side_Bits => 2);
   use Asm;

   Cycles_Per_Bit : constant := 2;

   --  Side-set values: LRCLK and BCLK
   Left_Low   : constant := 2#00#;
   Left_High  : constant := 2#01#;
   Right_Low  : constant := 2#10#;
   Right_High : constant := 2#11#;

   --  Labels
   Left_Loop  : constant Address := 0;
   Right_Loop : constant Address := 4;
   Entry_Slot : constant Address := 7;

   Code : constant Program :=
     (Last          => 7,
      Code          =>
        [Out_To (Pins, 1, Side => Left_Low),
         Jmp (Left_Loop, X_Decrement, Side => Left_High),
         --  The left sample's last bit: LRCLK rises
         Out_To (Pins, 1, Side => Right_Low),
         Set (X, 14, Side => Right_High),
         Out_To (Pins, 1, Side => Right_Low),
         Jmp (Right_Loop, X_Decrement, Side => Right_High),
         --  The right sample's last bit: LRCLK falls
         Out_To (Pins, 1, Side => Left_Low),
         --  Entry: fifteen more bits, then the last
         Set (X, 14, Side => Left_High)],
      Wrap_Target   => Left_Loop,
      Wrap          => Entry_Slot,
      Side_Bits     => 2,
      Side_Optional => False);
end Keel.PIO.I2S_Out_Program;
