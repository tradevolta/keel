--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Bmxx80.Bme280
  with SPARK_Mode => Off
is
   package KB renames Keel.Drivers.BME280;
   subtype Byte_Array is Keel.Device.I2c.Byte_Array;

   procedure Write_Register
     (S : in out Sensor; Reg, Value : Byte; Stat : out Status) is
   begin
      S.Device.Write ([Reg, Value], Stat);
   end Write_Register;

   procedure Open (S : in out Sensor; Stat : out Status) is
      Id : Byte_Array (0 .. 0);
      B1 : KB.Block_1;
      B2 : KB.Block_2;
   begin
      S.Opened := False;
      S.Device.Write_Read ([Reg_Id], Id, Stat);
      if Stat /= Ok then
         return;
      end if;
      if Id (0) /= Bme280_Id then
         Stat := Not_Supported;
         return;
      end if;
      S.Device.Write_Read ([Reg_Calib_1], B1, Stat);
      if Stat = Ok then
         S.Device.Write_Read ([Reg_Calib_2], B2, Stat);
      end if;
      if Stat /= Ok then
         return;
      end if;
      S.Cal := KB.Decode (B1, B2);
      S.Opened := True;
      Set_Power_Mode (S, Sleeping, Stat);
      S.Opened := Stat = Ok;
   end Open;

   function Is_Open (S : Sensor) return Boolean is (S.Opened);

   procedure Set_Temperature_Sampling (S : in out Sensor; V : Sampling)
   is
   begin
      S.T_S := V;
   end Set_Temperature_Sampling;

   procedure Set_Pressure_Sampling (S : in out Sensor; V : Sampling) is
   begin
      S.P_S := V;
   end Set_Pressure_Sampling;

   procedure Set_Humidity_Sampling (S : in out Sensor; V : Sampling) is
   begin
      S.H_S := V;
   end Set_Humidity_Sampling;

   procedure Set_Filter_Mode (S : in out Sensor; V : Filtering_Mode) is
   begin
      S.Filter := V;
   end Set_Filter_Mode;

   procedure Set_Standby_Time (S : in out Sensor; V : Standby_Time) is
   begin
      S.Standby := V;
   end Set_Standby_Time;

   function Temperature_Sampling (S : Sensor) return Sampling is
     (S.T_S);
   function Pressure_Sampling (S : Sensor) return Sampling is
     (S.P_S);
   function Humidity_Sampling (S : Sensor) return Sampling is
     (S.H_S);

   procedure Set_Power_Mode
     (S : in out Sensor; Mode : Power_Mode; Stat : out Status) is
   begin
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Write_Register (S, Reg_Ctrl_Hum, Ctrl_Hum (S.H_S), Stat);
      if Stat = Ok then
         Write_Register
           (S, Reg_Config, Config (S.Standby, S.Filter), Stat);
      end if;
      if Stat = Ok then
         Write_Register
           (S, Reg_Ctrl_Meas, Ctrl_Meas (S.T_S, S.P_S, Mode), Stat);
      end if;
   end Set_Power_Mode;

   function Get_Measurement_Duration
     (S : Sensor) return Keel.Time.Time_Span
   is (Measurement_Duration (S.T_S, S.P_S, S.H_S));

   procedure Read_Status
     (S : in out Sensor; Measuring : out Boolean; Stat : out Status)
   is
      B : Byte_Array (0 .. 0);
   begin
      Measuring := False;
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      S.Device.Write_Read ([Reg_Status], B, Stat);
      Measuring := Stat = Ok and then (B (0) and Measuring_Bit) /= 0;
   end Read_Status;

   procedure Read
     (S : in out Sensor; Result : out Read_Result; Stat : out Status)
   is
      B : Byte_Array (0 .. 7);
      T : KB.Centi_Celsius;
      Fine : KB.Fine_Temp;
      Q : KB.Q24_8_Pa;
      H : KB.Q22_10_RH;
      Valid : Boolean;
   begin
      Result := (others => <>);
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      --  press 0xF7 .. 0xF9, temp 0xFA .. 0xFC, hum 0xFD .. 0xFE
      S.Device.Write_Read ([Reg_Data], B, Stat);
      if Stat /= Ok or else S.T_S = Skipped then
         return;
      end if;
      KB.Compensate_T
        (S.Cal, To_Raw_20 (B (3), B (4), B (5)), T, Fine);
      Result.Temperature := T;
      Result.Temperature_Valid := True;
      if S.P_S /= Skipped then
         KB.Compensate_P
           (S.Cal, Fine, To_Raw_20 (B (0), B (1), B (2)), Q, Valid);
         Result.Pressure := To_Pascals (Q);
         Result.Pressure_Valid := Valid;
      end if;
      if S.H_S /= Skipped then
         KB.Compensate_H
           (S.Cal, Fine, Natural (B (6)) * 256 + Natural (B (7)), H,
            Valid);
         Result.Humidity := To_Centi_Percent (H);
         Result.Humidity_Valid := Valid;
      end if;
   end Read;

   procedure Reset (S : in out Sensor; Stat : out Status) is
   begin
      Write_Register (S, Reg_Reset, Reset_Word, Stat);
      S.Opened := False;
   end Reset;
end Keel.Device.Bmxx80.Bme280;
