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
