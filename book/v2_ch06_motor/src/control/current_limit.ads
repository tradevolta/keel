--  SPDX-License-Identifier: Apache-2.0
--  Current_Limit: the supervisor's rule for the duty, every 10 ms.
--  Under the limit the bound rises a fiftieth of full a reading;
--  over it, it falls a quarter at once. Three readings in a row at
--  Trip_At or more, and the motor must stop: a stall, or a short.
package Current_Limit
  with Pure, SPARK_Mode
is
   subtype Milliamps is Integer range -100_000 .. 100_000;
   --  The PWM's level for 100 %, as Keel.Drivers.TB6612's
   subtype Full_Scale is Positive range 1 .. 2**16;

   type State is record
      Max : Natural := 0;
      Over : Natural range 0 .. 3 := 0;
      Trip : Boolean := False;
   end record;

   Trip_Readings : constant := 3;

   procedure Next
     (S : in out State; Now : Milliamps;
      Full : Full_Scale; Limit, Trip_At : Positive)
     with Pre => S.Max <= Full and then Limit < Trip_At,
          Post => S.Max <= Full and then (if S.Trip then S.Max = 0);
end Current_Limit;
