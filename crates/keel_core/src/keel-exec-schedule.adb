--  SPDX-License-Identifier: Apache-2.0
package body Keel.Exec.Schedule
  with SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   function Start
     (Now : Keel.Time.Time; Phase : Keel.Time.Time_Span) return State is
     ((Next => Now + Phase, others => <>));

   procedure Advance
     (S      : in out State;
      Now    : Keel.Time.Time;
      Period : Period_Span)
   is
      P      : constant Long_Long_Integer := Long_Long_Integer (Period);
      Late   : constant Long_Long_Integer :=
        Long_Long_Integer (Now) - Long_Long_Integer (S.Next);
      --  Releases whose time has passed, besides the one that ran
      Missed : constant Long_Long_Integer := Late / P;
   begin
      S.Overruns := Count'Min (Count'Last, S.Overruns + Missed);
      S.Releases := Count'Min (Count'Last, S.Releases + 1);
      S.Next := Keel.Time.Time
        (Long_Long_Integer (S.Next) + (Missed + 1) * P);
   end Advance;
end Keel.Exec.Schedule;
