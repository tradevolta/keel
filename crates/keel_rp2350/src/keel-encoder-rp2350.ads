--  SPDX-License-Identifier: Apache-2.0
--  Keel.Encoder on the RP2350: Keel.PIO.Quadrature_Program in a PIO
--  state machine counts every edge of A and B, so the CPU only
--  reads the count, once a period, and never misses an edge to an
--  interrupt that came late. A is pin A, B is pin A + 1.
with Keel.GPIO;
with Keel.PIO;
with Keel.PIO.RP2350;

package Keel.Encoder.RP2350 is
   subtype Block is Keel.PIO.RP2350.Block;
   subtype Machine is Keel.PIO.RP2350.Machine;
   subtype Pin_Id is Keel.PIO.RP2350.Pin_Id range 0 .. 28;

   type Counter (B : Block; M : Machine; A : Pin_Id) is
     limited private;

   function Is_Open (C : Counter) return Boolean;

   --  Load the program into slot 0 of block B, take machine M and
   --  pins A and A + 1, with Bias on both, and count from zero.
   --  Clock divides the system clock for the machine: each edge
   --  must last longer than one time round the loop, at most 11
   --  machine cycles. In_Use: the machine or a pin has an owner.
   --  Not_Supported: slot 0 of B is taken, and the program jumps
   --  to slots counted from 0.
   procedure Open
     (C : in out Counter;
      Stat : out Status;
      Bias : Keel.GPIO.Pull := Keel.GPIO.Pull_Up;
      Clock : Keel.PIO.Divider := (Int => 1, Frac => 0))
     with Pre => Keel.PIO.RP2350.Is_Enabled (C.B)
                  and then not Is_Open (C),
          Post => Is_Open (C) = (Stat = Ok);

   --  The count now: the FIFO's old words are dropped, and the next
   --  one the machine pushes is taken. Timeout: none came, so the
   --  machine is not running.
   procedure Read (C : Counter; Value : out Count; Stat : out Status)
     with Pre => Is_Open (C);
private
   type Counter (B : Block; M : Machine; A : Pin_Id) is limited record
      Open : Boolean := False;
   end record;

   function Is_Open (C : Counter) return Boolean is (C.Open);
end Keel.Encoder.RP2350;
