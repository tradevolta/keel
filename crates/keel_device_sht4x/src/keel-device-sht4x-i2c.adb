--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C;

package body Keel.Device.SHT4x.I2C
  with SPARK_Mode => Off
is
   use type Keel.Drivers.Reading_Status;

   function Address (S : Sensor) return Keel.Bus.I2C.Device_Address is
     (S.Device.Settings_Of.Device_Address);

   procedure Finish
     (S : in out Sensor; R : Keel.Drivers.Reading_Status;
      Stat : out Status) is
   begin
      S.Last := R;
      Stat := (case R is
                 when Keel.Drivers.Ok => Ok,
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
      Driver.Serial_Number (S.Dev, S.Device.all, S.Serial, R, Address (S));
      Finish (S, R, Stat);
      S.Opened := Stat = Ok;
   end Open;

   function Is_Open (S : Sensor) return Boolean is (S.Opened);
   function Serial_Number_Of (S : Sensor) return Interfaces.Unsigned_32
   is (S.Serial);

   procedure Start_Measurement (S : in out Sensor; Stat : out Status) is
      R : Keel.Drivers.Reading_Status;
   begin
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Driver.Start (S.Dev, S.Device.all, R, Address (S));
      Finish (S, R, Stat);
   end Start_Measurement;

   function Is_Measuring (S : Sensor) return Boolean is
     (Driver.Measuring (S.Dev));

   procedure Read_Measurement
     (S : in out Sensor; Result : out Reading; Stat : out Status)
   is
      R : Keel.Drivers.Reading_Status;
      T : Driver.Centi_Celsius;
      H : Driver.Centi_Percent;
   begin
      Result := (others => <>);
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Driver.Collect (S.Dev, S.Device.all, T, H, R, Address (S));
      Finish (S, R, Stat);
      if Stat = Ok then
         Result := (Temperature => T, Humidity => H);
      end if;
   end Read_Measurement;

   procedure Reset (S : in out Sensor; Stat : out Status) is
   begin
      S.Device.Write_Byte (Driver.Soft_Reset, Stat);
      S.Opened := False;
   end Reset;

   function Last_Error (S : Sensor) return Keel.Drivers.Reading_Status is
     (S.Last);
end Keel.Device.SHT4x.I2C;
