--  SPDX-License-Identifier: Apache-2.0
--  The sampler: one SHT40 on a bus, measured once a period. Step
--  does whatever is due (start a measurement, collect it, give up on
--  it) and puts each good reading in a queue. Nothing here waits: the
--  caller calls Step as often as it likes.
--
--  GNATprove proves Step free of run-time errors (Silver) and proves
--  what it does to the queue and the counters (Gold).
with Keel.Bus.I2C;
with Keel.Drivers.SHT4x;
with Samples;           use Samples;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Sampler
  with SPARK_Mode
is
   --  'Old under "if" and "and then" is evaluated on entry anyway
   pragma Unevaluated_Use_Of_Old (Allow);

   package SHT is new Keel.Drivers.SHT4x (Bus);

   --  One measurement every Period_Ms. The sensor needs 8.3 ms; a
   --  measurement still refused after Give_Up_Ms is started over.
   Period_Ms  : constant := 1_000;
   Ready_Ms   : constant := 9;
   Give_Up_Ms : constant := 50;

   --  Counts that wrap after 2**32, like the log's
   type Counter is mod 2**32;

   type State is limited private;

   --  What happened to the readings: Pushed went into the queue,
   --  Dropped were good but the queue was full, Rejected failed (a
   --  bus error or a bad checksum), Restarts were given up on
   function Pushed (S : State) return Counter;
   function Dropped (S : State) return Counter;
   function Rejected (S : State) return Counter;
   function Restarts (S : State) return Counter;

   --  Do whatever is due. A reading goes in the queue, or is
   --  dropped and counted if the queue is full.
   procedure Step
     (S    : in out State;
      Port : in out Bus.Controller;
      Q    : in out Rings.Ring)
     with Post =>
       --  One reading at most, and it is counted exactly once
       (if Pushed (S) = Pushed (S)'Old + 1 then
          Rings.Length (Q) = Rings.Length (Q)'Old + 1
          and then Dropped (S) = Dropped (S)'Old
          and then Rejected (S) = Rejected (S)'Old
        elsif Dropped (S) = Dropped (S)'Old + 1 then
          Rings.Is_Full (Q)'Old
          and then Rings.Length (Q) = Rings.Length (Q)'Old
          and then Pushed (S) = Pushed (S)'Old
        else
          Rings.Length (Q) = Rings.Length (Q)'Old
          and then Pushed (S) = Pushed (S)'Old
          and then Dropped (S) = Dropped (S)'Old)
       --  Whatever was queued is still there, in order
       and then (for all I in 1 .. Rings.Length (Q)'Old =>
                   Rings.Contents (Q).Items (I)
                   = Rings.Contents (Q)'Old.Items (I))
       --  The counters only go up, by one at a time
       and then Rejected (S) - Rejected (S)'Old <= 1
       and then Restarts (S) - Restarts (S)'Old <= 1;

private
   type State is limited record
      Dev      : SHT.Device;
      Began    : Natural := 0;
      Started  : Boolean := False;
      Pushed   : Counter := 0;
      Dropped  : Counter := 0;
      Rejected : Counter := 0;
      Restarts : Counter := 0;
   end record;

   function Pushed (S : State) return Counter is (S.Pushed);
   function Dropped (S : State) return Counter is (S.Dropped);
   function Rejected (S : State) return Counter is (S.Rejected);
   function Restarts (S : State) return Counter is (S.Restarts);
end Sampler;
