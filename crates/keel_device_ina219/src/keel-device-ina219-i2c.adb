--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C;
with Keel.Drivers.INA219;

package body Keel.Device.INA219.I2C
  with SPARK_Mode => Off
is
   subtype Handle is Keel.Device.I2C_Bus.I2C_Handle'Class;

   --  The driver's register access, on the handle (which owns the
   --  address, so Address isn't needed)
   procedure Read_Register
     (B : in out Handle; Address : Natural; Register : Natural;
      Value : out Natural; Stat : out Keel.Status)
   is
      pragma Unreferenced (Address);
      Buf : Keel.Bus.I2C.Byte_Array (0 .. 1);
      S : Status;
   begin
      B.Write_Read ([Keel.Bus.I2C.Byte (Register)], Buf, S);
      Value := Natural (Buf (0)) * 256 + Natural (Buf (1));
      Stat := (if S = Ok then Keel.Ok else Keel.Timeout);
   end Read_Register;

   procedure Write_Register
     (B : in out Handle; Address : Natural; Register : Natural;
      Value : Natural; Stat : out Keel.Status)
   is
      pragma Unreferenced (Address);
      S : Status;
   begin
      B.Write
        ([Keel.Bus.I2C.Byte (Register),
          Keel.Bus.I2C.Byte (Value / 256 mod 256),
          Keel.Bus.I2C.Byte (Value mod 256)], S);
      Stat := (if S = Ok then Keel.Ok else Keel.Timeout);
   end Write_Register;

   package Driver is new Keel.Drivers.INA219
     (Handle, Read_Register, Write_Register);

   function To_Status (K : Keel.Status) return Status is
     (if K = Keel.Ok then Ok else Io_Error);

   function To_Config (W : Settings) return Driver.Config is
     (Bus_V => Driver.Bus_Range'Val (Bus_Voltage_Range'Pos (W.Bus_Range)),
      Gain => Driver.Shunt_Gain'Val (PGA_Sensitivity'Pos (W.Gain)),
      Bus_ADC => ADC_Code (W.Bus_ADC),
      Sh_ADC => ADC_Code (W.Shunt_ADC),
      Mode => Operating_Mode'Pos (W.Mode));

   procedure Set_Settings
     (S : in out Sensor; Want : Settings; Stat : out Status)
   is
      K : Keel.Status;
   begin
      if not S.Device.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      Driver.Configure (S.Device.all, To_Config (Want), K);
      Stat := To_Status (K);
      if Stat = Ok then
         S.Current := Want;
      end if;
   end Set_Settings;

   procedure Open
     (S : in out Sensor; Want : Settings := (others => <>);
      Stat : out Status) is
   begin
      S.Opened := False;
      Set_Settings (S, Want, Stat);
      S.Opened := Stat = Ok;
   end Open;

   function Is_Open (S : Sensor) return Boolean is (S.Opened);
   function Settings_Of (S : Sensor) return Settings is (S.Current);

   procedure Set_Calibration
     (S : in out Sensor; Current_LSB : Current_LSB_Microamps;
      Shunt : Shunt_Milliohms; Stat : out Status)
   is
      K : Keel.Status;
      V : constant Word := Driver.Calibration_For (Current_LSB, Shunt);
   begin
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Driver.Calibrate (S.Device.all, V, K);
      Stat := To_Status (K);
      if Stat = Ok then
         S.LSB := Current_LSB;
         S.Calibration := V;
      end if;
   end Set_Calibration;

   function Is_Calibrated (S : Sensor) return Boolean is
     (S.Calibration /= 0);
   function Calibration_Of (S : Sensor) return Word is (S.Calibration);

   procedure Read_Bus_Voltage
     (S : in out Sensor; Millivolts : out Natural; Stat : out Status)
   is
      K : Keel.Status;
      Fresh : Boolean;
   begin
      Millivolts := 0;
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Driver.Read_Bus (S.Device.all, Millivolts, Fresh, K);
      Stat := To_Status (K);
   end Read_Bus_Voltage;

   procedure Read_Shunt_Voltage
     (S : in out Sensor; Microvolts : out Integer; Stat : out Status)
   is
      K : Keel.Status;
   begin
      Microvolts := 0;
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Driver.Read_Shunt (S.Device.all, Microvolts, K);
      Stat := To_Status (K);
   end Read_Shunt_Voltage;

   procedure Read_Current
     (S : in out Sensor; Microamps : out Integer; Stat : out Status)
   is
      K : Keel.Status;
   begin
      Microamps := 0;
      if not S.Opened then
         Stat := Not_Open;
      elsif not Is_Calibrated (S) then
         Stat := Invalid_Config;
      else
         Driver.Read_Current (S.Device.all, S.LSB, Microamps, K);
         Stat := To_Status (K);
      end if;
   end Read_Current;

   procedure Read_Power
     (S : in out Sensor; Microwatts : out Natural; Stat : out Status)
   is
      K : Keel.Status;
   begin
      Microwatts := 0;
      if not S.Opened then
         Stat := Not_Open;
      elsif not Is_Calibrated (S) then
         Stat := Invalid_Config;
      else
         Driver.Read_Power (S.Device.all, S.LSB, Microwatts, K);
         Stat := To_Status (K);
      end if;
   end Read_Power;

   procedure Reset (S : in out Sensor; Stat : out Status) is
      K : Keel.Status;
   begin
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Write_Register (S.Device.all, 0, 16#00#, Reset_Word, K);
      Stat := To_Status (K);
      if Stat = Ok then
         S.Current := (others => <>);
         S.Calibration := 0;
      end if;
   end Reset;
end Keel.Device.INA219.I2C;
