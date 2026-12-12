--  SPDX-License-Identifier: Apache-2.0
package body Keel.Test.TAP
  with SPARK_Mode
is
   function Image (N : Count) return String is
      Digits_Of : constant String := "0123456789";
      Buf : String (1 .. 4) := [others => '0'];
      V : Natural := N;
      First : Positive range 1 .. 4 := 4;
   begin
      for I in reverse 1 .. 4 loop
         pragma Loop_Invariant (V <= Max_Checks);
         Buf (I) := Digits_Of (V mod 10 + 1);
         V := V / 10;
         if Buf (I) /= '0' then
            First := I;
         end if;
      end loop;
      declare
         Len : constant Positive := 5 - First;
         R : constant String (1 .. Len) := Buf (First .. 4);
      begin
         return R;
      end;
   end Image;

   procedure Start (R : out Run; Planned : Count) is
   begin
      R := (Planned => Planned, Done => 0, Failed => 0);
      Put_Line ("TAP version 14");
      Put_Line ("1.." & Image (Planned));
   end Start;

   procedure Check (R : in out Run; Passed : Boolean; Name : String)
   is
   begin
      R.Done := R.Done + 1;
      if Passed then
         Put_Line ("ok " & Image (R.Done) & " - " & Name);
      else
         R.Failed := R.Failed + 1;
         Put_Line ("not ok " & Image (R.Done) & " - " & Name);
      end if;
   end Check;

   procedure Skip (R : in out Run; Name, Why : String) is
   begin
      R.Done := R.Done + 1;
      Put_Line ("ok " & Image (R.Done) & " - " & Name & " # SKIP "
                & Why);
   end Skip;

   procedure Note (R : Run; Text : String) is
      pragma Unreferenced (R);
   begin
      Put_Line ("# " & Text);
   end Note;

   procedure Finish (R : Run) is
   begin
      if R.Done /= R.Planned then
         Put_Line ("# planned " & Image (R.Planned) & " but ran "
                   & Image (R.Done));
      end if;
      Put_Line ("# passed " & Image (R.Done - R.Failed) & " of "
                & Image (R.Planned));
   end Finish;

   function Starts (Line, With_Text : String) return Boolean is
     (Line'Length >= With_Text'Length
      and then (for all I in 0 .. With_Text'Length - 1 =>
                  Line (Line'First + I)
                  = With_Text (With_Text'First + I)));

   function Plan_Count (Line : String) return Count is
      N : Natural := 0;
   begin
      if not Starts (Line, "1..") or else Line'Length not in 4 .. 7
      then
         return 0;
      end if;
      for I in Line'First + 3 .. Line'Last loop
         pragma Loop_Invariant (N <= 999);
         if Line (I) not in '0' .. '9' then
            return 0;
         end if;
         N := N * 10 + (Character'Pos (Line (I)) - Character'Pos ('0'));
         if I < Line'Last and then N > 999 then
            return 0;
         end if;
      end loop;
      return N;
   end Plan_Count;

   function Classify (Line : String) return Line_Kind is
     (if Starts (Line, "TAP version ") then Version
      elsif Starts (Line, "1..") then Plan
      elsif Starts (Line, "ok ") then Pass
      elsif Starts (Line, "not ok ") then Fail
      elsif Starts (Line, "#") then Comment
      else Other);
end Keel.Test.TAP;
