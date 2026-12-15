--  SPDX-License-Identifier: Apache-2.0
package body Keel.LED
  with SPARK_Mode => Off
is
   use Keel.GPIO;
   use Keel.Time;

   procedure Apply
     (D      : in out LED;
      L      : in out Keel.IO.Line;
      Active : Boolean;
      Stat   : out Keel.Status)
   is
      S : Keel.Status;
   begin
      Keel.IO.Write
        (L, Level_For (Active, D.Config.Polarity), S);
      if S = Keel.Ok then
         D.Active := Active;
      end if;
      Stat := S;
   end Apply;

   procedure Initialize
     (D      : out LED;
      L      : in out Keel.IO.Line;
      Config : Configuration := Default_Configuration;
      Stat   : out Keel.Status)
   is
      S : Keel.Status;
   begin
      D.Config := Config;
      D.Active := False;
      D.Blink := Stopped;
      D.Period := Milliseconds (1_000);
      D.On_Time := Milliseconds (500);
      D.Off_Time := Milliseconds (500);
      D.Phase_Start := Zero;

      Keel.IO.Write (L, Level_For (False, D.Config.Polarity), S);
      Stat := S;
   end Initialize;

   procedure On
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      D.Blink := Stopped;
      Apply (D, L, True, S);
      Stat := S;
   end On;

   procedure Off
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      D.Blink := Stopped;
      Apply (D, L, False, S);
      Stat := S;
   end Off;

   procedure Set
     (D      : in out LED;
      L      : in out Keel.IO.Line;
      Active : Boolean;
      Stat   : out Keel.Status)
   is
      S : Keel.Status;
   begin
      D.Blink := Stopped;
      Apply (D, L, Active, S);
      Stat := S;
   end Set;

   procedure Toggle
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      D.Blink := Stopped;
      Apply (D, L, not D.Active, S);
      Stat := S;
   end Toggle;

   procedure Blink
     (D      : in out LED;
      L      : in out Keel.IO.Line;
      Period : Keel.Time.Duration;
      Duty   : Natural;
      Now    : Keel.Time.Time;
      Stat   : out Keel.Status)
   is
      On_Time : Keel.Time.Time_Span;
      S       : Keel.Status;
   begin
      if Duty < 1 or else Duty > 99 then
         Stat := Keel.Invalid_Config;
         return;
      end if;

      On_Time := Keel.Time.Time_Span
        (Long_Long_Integer (Period) * Long_Long_Integer (Duty) / 100);

      if On_Time < 1
        or else On_Time >= Keel.Time.Time_Span (Period)
      then
         Stat := Keel.Invalid_Config;
         return;
      end if;

      D.Period := Keel.Time.Time_Span (Period);
      D.On_Time := On_Time;
      D.Off_Time := Keel.Time.Time_Span (Period) - On_Time;
      D.Phase_Start := Now;
      D.Blink := On_Phase;

      Apply (D, L, True, S);
      Stat := S;
   end Blink;

   procedure Update
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Now  : Keel.Time.Time;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      case D.Blink is
         when Stopped =>
            Stat := Keel.Ok;

         when On_Phase =>
            if Now - D.Phase_Start >= D.On_Time then
               D.Phase_Start := D.Phase_Start + D.On_Time;
               D.Blink := Off_Phase;
               Apply (D, L, False, S);
               Stat := S;
            else
               Stat := Keel.Ok;
            end if;

         when Off_Phase =>
            if Now - D.Phase_Start >= D.Off_Time then
               D.Phase_Start := D.Phase_Start + D.Off_Time;
               D.Blink := On_Phase;
               Apply (D, L, True, S);
               Stat := S;
            else
               Stat := Keel.Ok;
            end if;
      end case;
   end Update;

   procedure Stop
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      D.Blink := Stopped;
      Apply (D, L, False, S);
      Stat := S;
   end Stop;

   function Is_On (D : LED) return Boolean is
     (D.Active);

   function State_Of (D : LED) return Blink_State is
     (D.Blink);

end Keel.LED;
