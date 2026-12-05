--  SPDX-License-Identifier: Apache-2.0
package body Model is
   W : Long_Float := 0.0;
   Turned : Long_Float := 0.0;
   Held : Boolean := False;

   procedure Reset is
   begin
      W := 0.0;
      Turned := 0.0;
      Held := False;
   end Reset;

   procedure Hold (On : Boolean) is
   begin
      Held := On;
   end Hold;

   procedure Step (Duty : Long_Float; Dt : Long_Float) is
      Drive : constant Long_Float :=
        (if abs Duty <= Deadband then 0.0
         else (abs Duty - Deadband) / (1.0 - Deadband)
              * (if Duty < 0.0 then -1.0 else 1.0));
   begin
      if Held then
         W := 0.0;
      else
         W := W + (Drive * No_Load - W) * Dt / Tau;
      end if;
      --  Tenths of rpm to counts: / 10 / 60 turns a second
      Turned := Turned + W / 600.0 * Per_Turn * Dt;
   end Step;

   function Speed return Long_Float is (W);

   function Count return Keel.Encoder.Count is
      Whole : constant Long_Long_Integer :=
        Long_Long_Integer (Long_Float'Floor (Turned));
   begin
      return Keel.Encoder.Count (Whole mod 2**32);
   end Count;
end Model;
