--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.VEML7700.I2C
  with SPARK_Mode => Off
is
   procedure Finish
     (S : in out Sensor; R : Keel.Drivers.Reading_Status;
      Stat : out Status) is
   begin
      S.Last := R;
      Stat := (case R is
                 when Keel.Drivers.Ok => Ok,
                 when Keel.Drivers.Wrong_Chip => Not_Supported,
                 when Keel.Drivers.Not_Ready => Not_Ready,
                 when others => Io_Error);
   end Finish;

   procedure Open (S : in out Sensor; Stat : out Status) is
      R : Keel.Drivers.Reading_Status;
   begin
      S.Opened := False;
      if not S.Device.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      Driver.Initialize
        (S.Dev, S.Device.all, R, S.Device.Settings_Of.Device_Address);
      Finish (S, R, Stat);
      S.Opened := Stat = Ok;
   end Open;

   function Is_Open (S : Sensor) return Boolean is (S.Opened);

   procedure Read_Step
     (S : in out Sensor; Result : out Reading; Done : out Boolean;
      Stat : out Status)
   is
      R : Keel.Drivers.Reading_Status;
   begin
      Result := (others => <>);
      Done := True;
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Driver.Step
        (S.Dev, S.Device.all, Result.Illuminance, Result.Counts, Done, R);
      Finish (S, R, Stat);
   end Read_Step;

   function Wait_Time (S : Sensor) return Keel.Time.Time_Span is
     (Keel.Time.Time_Span (Driver.Wait_Us (S.Dev)));
   function Setting_Of (S : Sensor) return Setting is
     (Driver.Current (S.Dev));
   function Last_Error (S : Sensor) return Keel.Drivers.Reading_Status is
     (S.Last);
end Keel.Device.VEML7700.I2C;
