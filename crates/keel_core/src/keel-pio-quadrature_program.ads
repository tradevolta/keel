--  SPDX-License-Identifier: Apache-2.0
--  The quadrature program: a counter for an encoder's A and B, in
--  a PIO state machine. Each time round it puts the last phase and
--  the new one side by side in the ISR, four bits, and jumps to
--  that slot: slots 0 to 15 are a table, one per pair of phases,
--  that says count, don't count, or (for an invalid jump) nothing.
--  Y holds the count and is pushed, without waiting, every time
--  round, so the RX FIFO always holds a recent value. The table is
--  made from Keel.Quadrature's Steps, so the program and the
--  software decoder of Volume 1, Chapter 9 agree on every pair.
--  Y counts down on a forward step, because a decrement is one
--  instruction (JMP Y--) and fits slot 14; the driver negates it.
--  The technique is the Pico SDK's quadrature_encoder example.
--  MOV PC, ISR jumps to a slot from 0, so the program must be
--  loaded at offset 0.
with Keel.PIO.Assembler;
with Keel.Quadrature;

package Keel.PIO.Quadrature_Program
  with SPARK_Mode
is
   package Asm is new Keel.PIO.Assembler;
   use Asm;

   --  A and B on two pins, A at the IN base: the phase is A + 2 B
   Pin_Count : constant := 2;

   Down : constant Address := 14;
   Update : constant Address := 15;
   Up : constant Address := 21;

   --  The table's slot for a pair: the old phase times four, plus
   --  the new
   function Action (Slot : Address) return Instruction is
     (case Keel.Quadrature.Steps
             (Keel.Quadrature.Phase (Slot / 4),
              Keel.Quadrature.Phase (Slot mod 4)) is
        when 1 => Jmp (Down),
        when -1 => Jmp (Up),
        when 0 => Jmp (Update))
     with Pre => Slot <= 13;

   --  Slot 14 does the decrement in place, slot 15 is the update
   pragma Assert (Keel.Quadrature.Steps (3, 2) = 1);
   pragma Assert (Keel.Quadrature.Steps (3, 3) = 0);

   function Slot_Code (Slot : Address) return Instruction is
     (case Slot is
        when 0 .. 13 => Action (Slot),
        --  JMP Y-- to the next slot: a decrement, whatever Y is
        when 14 => Jmp (Update, Y_Decrement),
        when 15 => Mov (ISR, Y),
        when 16 => Push (Block => False),
        --  The last phase from the OSR, then the new from the pins
        when 17 => Out_To (ISR, 2),
        when 18 => In_From (Pins, 2),
        when 19 => Mov (OSR, ISR),
        when 20 => Mov (PC, ISR),
        --  No increment: invert, decrement, invert
        when 21 => Mov (Y, Y, Invert),
        when 22 => Jmp (23, Y_Decrement),
        when 23 => Mov (Y, Y, Invert),
        when others => Nop);

   Code : constant Program :=
     (Last => 23,
      Code => [for S in Address range 0 .. 23 => Slot_Code (S)],
      Wrap_Target => Update,
      Wrap => 23,
      Side_Bits => 0,
      Side_Optional => False);
end Keel.PIO.Quadrature_Program;
