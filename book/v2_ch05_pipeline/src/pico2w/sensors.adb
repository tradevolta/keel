--  SPDX-License-Identifier: Apache-2.0
with Interfaces;
with Keel;                      use Keel;
with Keel.Bus.I2C;              use Keel.Bus.I2C;
with Keel.Drivers;              use Keel.Drivers;
with Keel.Drivers.BME280.I2C;
with Keel.Drivers.SHT4x;
with Keel.Time;
with Keel.Time.Jorvik;
with Sensor_Bus;                use Sensor_Bus;

package body Sensors is
   use type Keel.Time.Time;

   package BME is new Keel.Drivers.BME280.I2C (Sensor_Bus.Signature);
   package SHT is new Keel.Drivers.SHT4x (Sensor_Bus.Signature);

   Air   : BME.Device;
   Humid : SHT.Device;
   Fixes : Natural := 0;

   --  The longer of the two conversions, the BME280's 9.3 ms, and
   --  a little over
   Convert : constant Keel.Time.Time_Span := 11_000;

   function Name return String is ("BME280 + SHT40, " & Sensor_Bus.Name);
   function Recoveries return Natural is (Fixes);

   procedure Check_Bus (B : Keel.Bus.I2C.Status) is
      Result : Clear_Result;
      Clocks : Natural;
   begin
      if B in Bus_Stuck | Timeout then
         Recover (Result, Clocks);
         Fixes := Fixes + 1;
      end if;
   end Check_Bus;

   procedure Open (Found : out Natural) is
      Bus  : Keel.Status;
      Stat : Reading_Status;
      Serial : Interfaces.Unsigned_32;
   begin
      Found := 0;
      Sensor_Bus.Open (Bus);
      if Bus /= Ok then
         return;
      end if;
      BME.Initialize (Air, Port, Stat);
      if Stat = Ok then
         Found := Found + 1;
      end if;
      SHT.Serial_Number (Humid, Port, Serial, Stat);
      if Stat = Ok then
         Found := Found + 1;
      end if;
   end Open;

   procedure Read (S : in out Sample) is
      Stat    : Reading_Status;
      Air_Ok  : Boolean := False;
      Humid_Ok : Boolean := False;
      T  : SHT.Centi_Celsius;
      RH : SHT.Centi_Percent;
      R  : Keel.Drivers.BME280.Reading;
   begin
      if BME.Ready (Air) then
         BME.Start (Air, Port, Stat);
         Check_Bus (BME.Last_Bus_Status (Air));
      end if;
      SHT.Start (Humid, Port, Stat);
      Check_Bus (SHT.Last_Bus_Status (Humid));
      Keel.Time.Jorvik.Wait_Until (Keel.Time.Jorvik.Clock + Convert);
      if BME.Ready (Air) then
         BME.Collect (Air, Port, R, Stat);
         Check_Bus (BME.Last_Bus_Status (Air));
         if Stat = Ok then
            S.Centi_C := R.Centi_C;
            S.Centi_RH := R.Centi_RH;
            S.Pascals := R.Pascals;
            Air_Ok := True;
         end if;
      end if;
      SHT.Collect (Humid, Port, T, RH, Stat);
      Check_Bus (SHT.Last_Bus_Status (Humid));
      if Stat = Ok then
         S.SHT_C := T;
         S.SHT_RH := RH;
         Humid_Ok := True;
      end if;
      S.Good := Air_Ok and then Humid_Ok;
   end Read;
end Sensors;
