--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.MPU6050.I2C
  with SPARK_Mode => Off
is
   subtype Byte_Array is Keel.Device.I2C_Bus.Byte_Array;

   procedure Write_Register
     (S : in out Sensor; Reg, Value : Byte; Stat : out Status) is
   begin
      S.Device.Write ([Reg, Value], Stat);
   end Write_Register;

   --  Write it now if open; otherwise Open will
   procedure Apply
     (S : in out Sensor; Reg, Value : Byte; Stat : out Status) is
   begin
      if S.Opened then
         Write_Register (S, Reg, Value, Stat);
      else
         Stat := Ok;
      end if;
   end Apply;

   procedure Open (S : in out Sensor; Stat : out Status) is
      Id : Byte_Array (0 .. 0);
      Regs : constant array (1 .. 6) of Byte :=
        [Reg_Pwr_Mgmt_1, Reg_Pwr_Mgmt_2, Reg_Smplrt_Div, Reg_Config,
         Reg_Gyro_Config, Reg_Accel_Config];
      Values : constant array (1 .. 6) of Byte :=
        [Pwr_Mgmt_1 (Asleep => False), Pwr_Mgmt_2 (S.Standby),
         S.Divider, Config (S.Filter), Gyro_Config (S.Gyro),
         Accel_Config (S.Accel)];
   begin
      S.Opened := False;
      S.Device.Write_Read ([Reg_Who_Am_I], Id, Stat);
      if Stat /= Ok then
         return;
      end if;
      if Id (0) /= Who_Am_I_Value then
         Stat := Not_Supported;
         return;
      end if;
      for J in Regs'Range loop
         Write_Register (S, Regs (J), Values (J), Stat);
         exit when Stat /= Ok;
      end loop;
      S.Opened := Stat = Ok;
   end Open;

   function Is_Open (S : Sensor) return Boolean is (S.Opened);

   procedure Set_Accelerometer_Range
     (S : in out Sensor; V : Accelerometer_Range; Stat : out Status) is
   begin
      Apply (S, Reg_Accel_Config, Accel_Config (V), Stat);
      if Stat = Ok then
         S.Accel := V;
      end if;
   end Set_Accelerometer_Range;

   procedure Set_Gyroscope_Range
     (S : in out Sensor; V : Gyroscope_Range; Stat : out Status) is
   begin
      Apply (S, Reg_Gyro_Config, Gyro_Config (V), Stat);
      if Stat = Ok then
         S.Gyro := V;
      end if;
   end Set_Gyroscope_Range;

   procedure Set_Low_Pass_Filter
     (S : in out Sensor; V : Low_Pass_Filter; Stat : out Status) is
   begin
      Apply (S, Reg_Config, Config (V), Stat);
      if Stat = Ok then
         S.Filter := V;
      end if;
   end Set_Low_Pass_Filter;

   procedure Set_Sample_Rate_Divider
     (S : in out Sensor; V : Byte; Stat : out Status) is
   begin
      Apply (S, Reg_Smplrt_Div, V, Stat);
      if Stat = Ok then
         S.Divider := V;
      end if;
   end Set_Sample_Rate_Divider;

   procedure Set_Standby
     (S : in out Sensor; V : Standby_Axes; Stat : out Status) is
   begin
      Apply (S, Reg_Pwr_Mgmt_2, Pwr_Mgmt_2 (V), Stat);
      if Stat = Ok then
         S.Standby := V;
      end if;
   end Set_Standby;

   function Accelerometer_Range_Of
     (S : Sensor) return Accelerometer_Range is (S.Accel);
   function Gyroscope_Range_Of (S : Sensor) return Gyroscope_Range is
     (S.Gyro);
   function Low_Pass_Filter_Of (S : Sensor) return Low_Pass_Filter is
     (S.Filter);
   function Sample_Rate_Divider_Of (S : Sensor) return Byte is
     (S.Divider);
   function Standby_Of (S : Sensor) return Standby_Axes is (S.Standby);
   function Sample_Rate_Hz (S : Sensor) return Positive is
     (Sample_Rate_Hz (S.Filter, S.Divider));

   procedure Sleep (S : in out Sensor; Stat : out Status) is
   begin
      if not S.Opened then
         Stat := Not_Open;
      else
         Write_Register (S, Reg_Pwr_Mgmt_1, Pwr_Mgmt_1 (True), Stat);
      end if;
   end Sleep;

   procedure Wake (S : in out Sensor; Stat : out Status) is
   begin
      if not S.Opened then
         Stat := Not_Open;
      else
         Write_Register (S, Reg_Pwr_Mgmt_1, Pwr_Mgmt_1 (False), Stat);
      end if;
   end Wake;

   procedure Reset (S : in out Sensor; Stat : out Status) is
   begin
      Write_Register (S, Reg_Pwr_Mgmt_1, Device_Reset_Bit, Stat);
      S.Opened := False;
   end Reset;

   procedure Read_Burst
     (S : in out Sensor; B : out Burst; Stat : out Status)
   is
      Raw : Byte_Array (0 .. 13);
   begin
      B := [others => 0];
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      S.Device.Write_Read ([Reg_Accel_Xout_H], Raw, Stat);
      if Stat = Ok then
         for J in B'Range loop
            B (J) := Raw (J);
         end loop;
      end if;
   end Read_Burst;

   procedure Read
     (S : in out Sensor; Result : out Reading; Stat : out Status)
   is
      B : Burst;
   begin
      Result := (others => <>);
      Read_Burst (S, B, Stat);
      if Stat = Ok then
         Result := Decode (B, S.Accel, S.Gyro, S.Bias);
      end if;
   end Read;

   procedure Read_Acceleration
     (S : in out Sensor; Value : out Vector; Stat : out Status)
   is
      R : Reading;
   begin
      Read (S, R, Stat);
      Value := R.Acceleration;
   end Read_Acceleration;

   procedure Read_Rotation
     (S : in out Sensor; Value : out Vector; Stat : out Status)
   is
      R : Reading;
   begin
      Read (S, R, Stat);
      Value := R.Rotation;
   end Read_Rotation;

   procedure Read_Temperature
     (S : in out Sensor; Value : out Integer; Stat : out Status)
   is
      R : Reading;
   begin
      Read (S, R, Stat);
      Value := R.Temperature;
   end Read_Temperature;

   procedure Calibrate_Gyroscope
     (S : in out Sensor; Samples : Positive; Stat : out Status)
   is
      B : Burst;
      SX, SY, SZ : Integer := 0;
   begin
      for N in 1 .. Samples loop
         Read_Burst (S, B, Stat);
         if Stat /= Ok then
            return;
         end if;
         SX := SX + Raw_At (B, 4);
         SY := SY + Raw_At (B, 5);
         SZ := SZ + Raw_At (B, 6);
      end loop;
      S.Bias := (SX / Samples, SY / Samples, SZ / Samples);
   end Calibrate_Gyroscope;

   function Gyroscope_Bias (S : Sensor) return Vector is (S.Bias);
end Keel.Device.MPU6050.I2C;
