--  SPDX-License-Identifier: Apache-2.0
package body Keel.Time.Jorvik is
   use type Ada.Real_Time.Time;
   use type Ada.Real_Time.Time_Span;

   function Micros_Of (T : Ada.Real_Time.Time) return Long_Long_Integer is
      Whole : Ada.Real_Time.Seconds_Count;
      Part  : Ada.Real_Time.Time_Span;
   begin
      Ada.Real_Time.Split (T, Whole, Part);
      return Long_Long_Integer (Whole) * 1_000_000
        + Long_Long_Integer (Part / Ada.Real_Time.Microseconds (1));
   end Micros_Of;

   Epoch        : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   Epoch_Micros : constant Long_Long_Integer := Micros_Of (Epoch);

   function Clock return Keel.Time.Time is
     (Keel.Time.Time
        (Long_Long_Integer'Min
           (Micros_Of (Ada.Real_Time.Clock) - Epoch_Micros,
            Long_Long_Integer (Max_Clock))));

   function To_Real_Time (T : Keel.Time.Time) return Ada.Real_Time.Time is
      Micros : constant Long_Long_Integer := Long_Long_Integer (T);
   begin
      return Epoch
        + Ada.Real_Time.Seconds (Integer (Micros / 1_000_000))
        + Ada.Real_Time.Microseconds (Integer (Micros mod 1_000_000));
   end To_Real_Time;

   procedure Wait_Until (Deadline : Keel.Time.Time) is
   begin
      delay until To_Real_Time (Deadline);
   end Wait_Until;

   package Fits is new Keel.Time.Clock_Signature (Clock, Wait_Until);
   pragma Unreferenced (Fits);
end Keel.Time.Jorvik;
