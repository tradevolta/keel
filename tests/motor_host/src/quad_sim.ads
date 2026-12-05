--  SPDX-License-Identifier: Apache-2.0
--  Quad_Sim: one state machine, a cycle an instruction, for the
--  instructions the quadrature program uses (JMP always and Y--;
--  IN PINS; OUT ISR; PUSH without blocking; MOV between Y, ISR,
--  OSR, PC and NULL, with invert), decoded from the bits as the
--  datasheet lays them out. Two input pins, A and B, that the test
--  moves; an RX FIFO of eight, as Join_RX gives.
with Keel.PIO; use Keel.PIO;

package Quad_Sim is
   type Machine is private;

   --  The driver's start: the forced instructions, then the program
   procedure Start (M : out Machine; A, B : Boolean);

   procedure Set_Pins (M : in out Machine; A, B : Boolean);
   procedure Run (M : in out Machine; Cycles : Natural);

   --  As Keel.Encoder.RP2350 reads: empty the FIFO, whose words
   --  may be old, then run until a fresh one arrives
   procedure Read (M : in out Machine; W : out Word; Got : out Boolean);
   --  The oldest word, without draining: what a careless read gets
   function Oldest (M : Machine) return Word;

   function Y (M : Machine) return Word;
   function Cycle (M : Machine) return Natural;
   --  The most cycles between two reads of the pins so far
   function Longest_Gap (M : Machine) return Natural;
   function Pushes (M : Machine) return Natural;
private
   type Fifo is array (0 .. 7) of Word;

   type Machine is record
      PC : Address := 0;
      X, Y : Word := 0;
      ISR, OSR : Word := 0;
      ISR_Count : Natural := 0;
      OSR_Count : Natural := 0;
      Pins : Word := 0;
      RX : Fifo := [others => 0];
      Level : Natural := 0;
      Now : Natural := 0;
      Last_In : Natural := 0;
      Gap : Natural := 0;
      Pushed : Natural := 0;
   end record;
end Quad_Sim;
