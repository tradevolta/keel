--  SPDX-License-Identifier: Apache-2.0
--  Sim_Audio: one PIO state machine, cycle by cycle, for the two
--  audio programs' instructions (JMP always and X--; OUT PINS, 1;
--  IN PINS, 1; SET X; MOV Y, Y; side-set of 1 or 2 bits, no delay),
--  with autopull at 32, shifting left. It runs the assembler's words,
--  so what it reports is the program's own timing. The pins' levels
--  are logged for every cycle; IN only marks the cycles it samples
--  in, and the test decides what the microphone drove there.
with Keel.PIO; use Keel.PIO;

package Sim_Audio is
   type Word_Array is array (Positive range <>) of Word;

   type Cycle_State is record
      Side    : Natural := 0;     --  the side-set pins, bit 0 first
      Data    : Boolean := False; --  the OUT pin
      Samples : Boolean := False; --  IN reads the pin in this cycle
   end record;

   type Trace is array (Natural range <>) of Cycle_State;

   --  Run P from slot 0 for Log'Length cycles, or until OUT finds
   --  Words used up (Stalled: the rest of Log repeats the last
   --  cycle). With Forced, first execute First, a JMP the driver
   --  forces on the machine, and go on from where it leads.
   procedure Run
     (P       : Program;
      Words   : Word_Array;
      Log     : out Trace;
      Stalled : out Boolean;
      Forced  : Boolean := False;
      First   : Instruction := 0);
end Sim_Audio;
