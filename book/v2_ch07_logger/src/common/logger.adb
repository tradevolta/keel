--  SPDX-License-Identifier: Apache-2.0
with Board;
with Calibration;
with Keel.FS; use type Keel.FS.Result;
with Keel.Drivers; use type Keel.Drivers.Reading_Status;
with Keel.RTC;
with Settings;
with Sink;
with Station; use Station;
with Text; use Text;
with Wall_Clock;

package body Logger is
   Every : Seconds := 10;
   Boots : Natural := 0;
   Count : Natural := 0;
   Fails : Natural := 0;
   Last_Log : Natural := 0;

   --  Uptime wraps after 24.8 days: compare by difference, as the
   --  station does
   Wrap : constant Long_Long_Integer :=
     Long_Long_Integer (Natural'Last) + 1;
   function Since (T : Natural) return Natural is
     (Natural ((Long_Long_Integer (Board.Uptime_Ms)
                - Long_Long_Integer (T)) mod Wrap));

   function Digits_Of (N, Width : Natural) return String is
      R : String (1 .. Width);
      V : Natural := N;
   begin
      for I in reverse R'Range loop
         R (I) := Character'Val (48 + V mod 10);
         V := V / 10;
      end loop;
      return R;
   end Digits_Of;

   procedure Start is
      S : Keel.FS.Result;
   begin
      Every := Seconds'Max (1, Seconds'Min (86_400,
                 Settings.Get ("period", 10)));
      Boots := Settings.Get ("boots", 0) + 1;
      Settings.Put ("boots", Boots, S);
      Last_Log := Board.Uptime_Ms;
   end Start;

   function File_Name return String is
   begin
      if Wall_Clock.Is_Set then
         declare
            T : constant Keel.RTC.Date_Time := Wall_Clock.Now;
         begin
            return Digits_Of (T.Year mod 100, 2)
              & Digits_Of (T.Month, 2) & Digits_Of (T.Day, 2)
              & Digits_Of (T.Hour, 2) & ".CSV";
         end;
      end if;
      return "B" & Digits_Of (Boots mod 10_000, 4)
        & Digits_Of (Board.Uptime_Ms / 3_600_000 mod 1_000, 3)
        & ".CSV";
   end File_Name;

   function Time_Field return String is
   begin
      if not Wall_Clock.Is_Set then
         return "";
      end if;
      declare
         T : constant Keel.RTC.Date_Time := Wall_Clock.Now;
      begin
         return Digits_Of (T.Year, 4) & "-" & Digits_Of (T.Month, 2)
           & "-" & Digits_Of (T.Day, 2) & " " & Digits_Of (T.Hour, 2)
           & ":" & Digits_Of (T.Minute, 2) & ":"
           & Digits_Of (T.Second, 2);
      end;
   end Time_Field;

   --  One line: empty fields for a sensor that didn't answer
   function Line return String is
      R : constant Readings := Last;
      C : constant Calibration.Offsets := Calibration.Current;
      BME : constant Boolean := State (BME280).Status = Keel.Drivers.Ok;
      SHT : constant Boolean := State (SHT40).Status = Keel.Drivers.Ok;
      Lux : constant Boolean :=
        State (VEML7700).Status = Keel.Drivers.Ok;
   begin
      return Time_Field & "," & Image (Board.Uptime_Ms / 1_000) & ","
        & (if BME then Fixed (R.Air.Centi_C + C.Centi_C, 2) else "")
        & ","
        & (if BME then Fixed (R.Air.Pascals + C.Pascals, 2) else "")
        & ","
        & (if BME then Fixed (R.Air.Centi_RH + C.Centi_RH, 2) else "")
        & "," & (if SHT then Fixed (R.SHT_C, 2) else "")
        & "," & (if SHT then Fixed (R.SHT_RH, 2) else "")
        & ","
        & (if Lux
           then Fixed (Integer (Long_Long_Integer'Min
                                  (R.Milli_Lux, 2**31 - 1)), 3)
           else "");
   end Line;

   procedure Poll is
      Good : Boolean;
   begin
      if Since (Last_Log) < Every * 1_000 or else Last.Cycles = 0 then
         return;
      end if;
      Last_Log := Board.Uptime_Ms;
      Sink.Append (File_Name, Header, Line, Good);
      if Good then
         Count := Count + 1;
      else
         Fails := Fails + 1;
      end if;
   end Poll;

   function Period return Seconds is (Every);

   procedure Set_Period (S : Seconds; Saved : out Boolean) is
      R : Keel.FS.Result;
   begin
      Every := S;
      Settings.Put ("period", S, R);
      Saved := R = Keel.FS.Ok;
   end Set_Period;

   function Boot return Natural is (Boots);
   function Lines return Natural is (Count);
   function Failures return Natural is (Fails);
end Logger;
