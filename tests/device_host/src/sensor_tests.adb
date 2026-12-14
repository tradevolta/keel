--  SPDX-License-Identifier: Apache-2.0
--  The MPU-6050, DS18B20 and WS2812 bindings on the host. The MPU-6050
--  sits on Fake_I2C's register file at 0x68; the DS18B20s on
--  Keel.OneWire.Fake, slot by slot, through
--  Keel.Device.One_Wire_Bus.Bus_Adapter; the chain on Fake_Strip.
--  The DS18B20 values are the datasheet's Table 1 (19-7487 Rev 6);
--  the MPU-6050 ones follow from the sensitivities in PS-MPU-6000A-00
--  rev 3.4 and RM-MPU-6000A-00 rev 4.2's temperature formula.
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel;
with Keel.Bus.I2C;
with Keel.OneWire;
with Keel.OneWire.Fake;
with Keel.Drivers.WS2812;
with Keel.Time;
with Keel.Device; use Keel.Device;
with Keel.Device.I2C_Bus.Bus_Adapter;
with Keel.Device.One_Wire_Bus; use Keel.Device.One_Wire_Bus;
with Keel.Device.One_Wire_Bus.Bus_Adapter;
with Keel.Device.MPU6050; use Keel.Device.MPU6050;
with Keel.Device.MPU6050.I2C;
with Keel.Device.DS18B20;
with Keel.Device.DS18B20.One_Wire;
with Keel.Device.WS2812;
with Keel.Device.WS2812.LED_Strip;
with Keel.Device.WS2812.LED_Strip.Bus_Adapter;
with Fake_I2C;
with Fake_Strip;

procedure Sensor_Tests (Failures : in out Natural) is
   package DS renames Keel.Device.DS18B20;
   package WS renames Keel.Device.WS2812;
   package Px renames Keel.Drivers.WS2812;
   use type Keel.OneWire.Status;
   use type Keel.OneWire.Byte;
   use type Keel.OneWire.Byte_Array;
   use type Px.Pixel_Bits;
   use type Px.Colour;
   use type WS.Byte_Array;
   use type DS.Resolution;
   use type Keel.Time.Time_Span;

   package I2C_Sig is new Keel.Bus.I2C.Controller_Signature
     (Fake_I2C.Controller, Fake_I2C.Write, Fake_I2C.Read,
      Fake_I2C.Write_Read);
   package On_I2C is new Keel.Device.I2C_Bus.Bus_Adapter (I2C_Sig);
   package Wire_Sig is new Keel.OneWire.Bus_Signature
     (Keel.OneWire.Fake.Bus, Keel.OneWire.Fake.Reset,
      Keel.OneWire.Fake.Touch);
   package On_Wire is new Keel.Device.One_Wire_Bus.Bus_Adapter (Wire_Sig);
   package Strip_Sig is new Px.Strip_Signature
     (Fake_Strip.Strip, Fake_Strip.Put, Fake_Strip.Latch);
   package On_Strip is
     new Keel.Device.WS2812.LED_Strip.Bus_Adapter (Strip_Sig);

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function ROM_Of (Family, Serial : Keel.OneWire.Byte)
     return Keel.OneWire.ROM_Code
   is
      R : Keel.OneWire.ROM_Code := [Family, Serial, 2, 3, 4, 5, 6, 0];
   begin
      R (8) := Keel.OneWire.CRC8 (R (1 .. 7));
      return R;
   end ROM_Of;

   Stat : Status;
begin
   ---------------------------------------------------------------
   --  MPU-6050: pure decoding
   ---------------------------------------------------------------
   Check ("MPU6050 16384 at 2 g -> 1000 mg",
          To_Milli_G (16_384, Range_2G) = 1_000);
   Check ("MPU6050 -2048 at 16 g -> -1000 mg",
          To_Milli_G (-2_048, Range_16G) = -1_000);
   Check ("MPU6050 131 at 250 dps -> 1000 mdps",
          To_Milli_Dps (131, Range_250_Dps) = 1_000);
   Check ("MPU6050 -164 at 2000 dps -> -10000 mdps",
          To_Milli_Dps (-164, Range_2000_Dps) = -10_000);
   Check ("MPU6050 TEMP_OUT -521 -> 35.00 C",
          To_Centi_Celsius (-521) = 3_500);
   Check ("MPU6050 TEMP_OUT 0 -> 36.53 C", To_Centi_Celsius (0) = 3_653);
   Check ("MPU6050 To_Raw_16 (FF, FE) -> -2", To_Raw_16 (16#FF#, 16#FE#) = -2);
   Check ("MPU6050 config bytes",
          Accel_Config (Range_8G) = 16#10# and then
          Gyro_Config (Range_2000_Dps) = 16#18# and then
          Config (Hz_5) = 6 and then
          Pwr_Mgmt_1 (False) = 1 and then Pwr_Mgmt_1 (True) = 16#41#);
   Check ("MPU6050 standby bits",
          Pwr_Mgmt_2 ((Accel_X => True, Gyro_Z => True, others => False))
            = 16#21#);
   Check ("MPU6050 sample rate 1 kHz / 10 = 100 Hz, 8 kHz unfiltered",
          Sample_Rate_Hz (Hz_44, 9) = 100
          and then Sample_Rate_Hz (Hz_260, 0) = 8_000);

   ---------------------------------------------------------------
   --  MPU-6050 on the fake bus
   ---------------------------------------------------------------
   declare
      B : aliased Fake_I2C.Controller;
      D : aliased On_I2C.Device (B'Access);
      S : Keel.Device.MPU6050.I2C.Sensor (D'Access);
      R : Reading;
      V : Vector;
      package M renames Keel.Device.MPU6050.I2C;
   begin
      B.Address := Default_I2C_Address;
      B.Regs := [others => 0];
      D.Open ((Device_Address => Default_I2C_Address), Stat);
      Fake_I2C.Set_Register (B, Reg_Who_Am_I, 16#70#);
      M.Open (S, Stat);
      Check ("MPU6050 wrong WHO_AM_I -> Not_Supported",
             Stat = Not_Supported and then not M.Is_Open (S));
      Fake_I2C.Set_Register (B, Reg_Who_Am_I, Who_Am_I_Value);
      Fake_I2C.Set_Register (B, Reg_Pwr_Mgmt_1, 16#40#);  --  asleep
      M.Set_Accelerometer_Range (S, Range_4G, Stat);
      Check ("MPU6050 setter before Open is kept", Stat = Ok
             and then M.Accelerometer_Range_Of (S) = Range_4G
             and then Fake_I2C.Register (B, Reg_Accel_Config) = 0);
      M.Open (S, Stat);
      Check ("MPU6050 Open wakes on PLL and writes settings",
             Stat = Ok and then M.Is_Open (S)
             and then Fake_I2C.Register (B, Reg_Pwr_Mgmt_1) = 1
             and then Fake_I2C.Register (B, Reg_Accel_Config) = 16#08#
             and then Fake_I2C.Register (B, Reg_Config) = 3
             and then Fake_I2C.Register (B, Reg_Smplrt_Div) = 9);
      M.Set_Gyroscope_Range (S, Range_500_Dps, Stat);
      Check ("MPU6050 gyro range written at once",
             Stat = Ok
             and then Fake_I2C.Register (B, Reg_Gyro_Config) = 16#08#);
      --  ax = 8192 (1 g at 4 g), ay = -8192, az = 0, temp -521,
      --  gx = 655 (10 dps at 500), gy = -655, gz = 0
      for J in Unsigned_8 range 0 .. 13 loop
         Fake_I2C.Set_Register
           (B, Reg_Accel_Xout_H + J,
            (case J is
               when 0 => 16#20#, when 1 => 16#00#,
               when 2 => 16#E0#, when 3 => 16#00#,
               when 6 => 16#FD#, when 7 => 16#F7#,
               when 8 => 16#02#, when 9 => 16#8F#,
               when 10 => 16#FD#, when 11 => 16#71#,
               when others => 0));
      end loop;
      M.Read (S, R, Stat);
      Check ("MPU6050 burst read: 1000/-1000/0 mg",
             Stat = Ok and then R.Acceleration = (1_000, -1_000, 0));
      Check ("MPU6050 burst read: 10000/-10000/0 mdps, 35.00 C",
             R.Rotation = (10_000, -10_000, 0)
             and then R.Temperature = 3_500);
      M.Calibrate_Gyroscope (S, 4, Stat);
      M.Read_Rotation (S, V, Stat);
      Check ("MPU6050 calibration removes the still bias",
             Stat = Ok and then M.Gyroscope_Bias (S) = (655, -655, 0)
             and then V = (0, 0, 0));
      M.Sleep (S, Stat);
      Check ("MPU6050 Sleep sets SLEEP",
             Stat = Ok
             and then Fake_I2C.Register (B, Reg_Pwr_Mgmt_1) = 16#41#);
      Fake_I2C.Fail_Next (B, Keel.Bus.I2C.No_Device);
      M.Read (S, R, Stat);
      Check ("MPU6050 failed read -> Io_Error, No_Device",
             Stat = Io_Error and then
             Keel.Bus.I2C."=" (D.Last_Bus_Status, Keel.Bus.I2C.No_Device));
      M.Reset (S, Stat);
      M.Read (S, R, Stat);
      Check ("MPU6050 after Reset -> Not_Open", Stat = Not_Open);
   end;

   ---------------------------------------------------------------
   --  DS18B20: pure decoding (datasheet Table 1)
   ---------------------------------------------------------------
   Check ("DS18B20 07D0 -> 125.00 C",
          DS.Hundredths (DS.To_Raw_16 (16#D0#, 16#07#)) = 12_500);
   Check ("DS18B20 0191 -> 25.06 C",
          DS.Hundredths (DS.To_Raw_16 (16#91#, 16#01#)) = 2_506);
   Check ("DS18B20 FFF8 -> -0.50 C",
          DS.Hundredths (DS.To_Raw_16 (16#F8#, 16#FF#)) = -50);
   Check ("DS18B20 FF5E -> -10.13 C",
          DS.Hundredths (DS.To_Raw_16 (16#5E#, 16#FF#)) = -1_013);
   Check ("DS18B20 FC90 -> -55.00 C",
          DS.Hundredths (DS.To_Raw_16 (16#90#, 16#FC#)) = -5_500);
   Check ("DS18B20 masks undefined bits at 9 and 11 bits",
          DS.Masked (16#0191#, DS.Bits_9) = 16#0190#
          and then DS.Masked (-161, DS.Bits_11) = -162
          and then DS.Masked (16#0191#, DS.Bits_12) = 16#0191#);
   Check ("DS18B20 config bytes and conversion times",
          DS.Config_Byte (DS.Bits_9) = 16#1F#
          and then DS.Config_Byte (DS.Bits_12) = 16#7F#
          and then DS.Resolution_Of (Keel.OneWire.Byte'(16#5F#)) = DS.Bits_11
          and then DS.Conversion_Time (DS.Bits_9) = 93_750
          and then DS.Conversion_Time (DS.Bits_12) = 750_000);
   Check ("DS18B20 alarm limits two's complement",
          DS.To_Limit (16#C9#) = -55 and then DS.From_Limit (-55) = 16#C9#
          and then DS.Settings_Bytes (125, -55, DS.Bits_10)
                     = [16#7D#, 16#C9#, 16#3F#]);

   ---------------------------------------------------------------
   --  DS18B20 on the slot-level fake bus
   ---------------------------------------------------------------
   declare
      Bus : aliased Keel.OneWire.Fake.Bus;
      H : aliased On_Wire.Host (Bus'Access);
      S : DS.One_Wire.Sensor (H'Access);
      S2 : DS.One_Wire.Sensor (H'Access);
      A : constant Keel.OneWire.ROM_Code := ROM_Of (16#28#, 16#11#);
      C : constant Keel.OneWire.ROM_Code := ROM_Of (16#28#, 16#22#);
      Search : Search_State := Fresh_Search;
      ROM : Keel.OneWire.ROM_Code;
      Found : Boolean;
      N : Natural := 0;
      T : Integer;
      Busy : Boolean;
      package O renames DS.One_Wire;
   begin
      Find_Next (H, Search, ROM, Found, Stat);
      Check ("1-Wire handle not open -> Not_Open", Stat = Not_Open);
      H.Open (Stat);
      Check ("1-Wire handle Open -> Ok", Stat = Ok and then Is_Open (H));
      O.Open_First (S, Stat);
      Check ("DS18B20 Open_First on an empty bus -> Io_Error, No_Device",
             Stat = Io_Error
             and then O.Last_Error (S) = Keel.OneWire.No_Device);
      Keel.OneWire.Fake.Attach (Bus, A, 16#0191#);
      Keel.OneWire.Fake.Attach (Bus, C, -162);
      loop
         Find_Next (H, Search, ROM, Found, Stat);
         exit when not Found or else Stat /= Ok;
         N := N + 1;
      end loop;
      Check ("1-Wire Find_Next finds both devices, then ends Ok",
             N = 2 and then Stat = Ok);
      O.Open (S, ROM_Of (16#10#, 1), Stat);
      Check ("DS18B20 Open with another family -> Invalid_Config",
             Stat = Invalid_Config);
      O.Open_First (S, Stat);
      Check ("DS18B20 Open_First -> Ok, settings from the scratchpad",
             Stat = Ok and then O.Resolution_Of (S) = DS.Bits_12
             and then O.High_Alarm_Of (S) = 75
             and then O.Low_Alarm_Of (S) = 70
             and then not O.Is_Parasite_Powered (S));
      --  The search takes the 0 branch first: serial 0x22 before 0x11
      Check ("DS18B20 Open_First takes the first in search order",
             O.Address (S) = C);
      O.Open (S2, A, Stat);
      Check ("DS18B20 Open by ROM code -> Ok", Stat = Ok
             and then O.Address (S2) = A);
      O.Start_All (H, Stat);
      Check ("DS18B20 Start_All -> Ok", Stat = Ok);
      O.Is_Converting (S, Busy, Stat);
      Check ("DS18B20 Is_Converting -> done", Stat = Ok and then not Busy);
      O.Read_Temperature (S2, T, Stat);
      Check ("DS18B20 device 0x11 reads 25.06 C",
             Stat = Ok and then T = 2_506);
      O.Read_Temperature (S, T, Stat);
      Check ("DS18B20 device 0x22 reads -10.13 C",
             Stat = Ok and then T = -1_013);
      O.Set_Alarm_Limits (S, 30, 20, Stat);
      Check ("DS18B20 Low > High -> Invalid_Config", Stat = Invalid_Config);
      O.Set_Resolution (S, DS.Bits_10, Stat);
      Check ("DS18B20 Set_Resolution writes -> Ok, kept",
             Stat = Ok and then O.Resolution_Of (S) = DS.Bits_10
             and then O.Conversion_Time (S) = 187_500);
      Keel.OneWire.Fake.Corrupt_Next_Byte (Bus);
      O.Read_Temperature (S, T, Stat);
      Check ("DS18B20 damaged scratchpad -> Io_Error, CRC_Error",
             Stat = Io_Error
             and then O.Last_Error (S) = Keel.OneWire.CRC_Error);
      Keel.OneWire.Fake.Short_To_Ground (Bus);
      O.Read_Temperature (S, T, Stat);
      Check ("DS18B20 line shorted low -> Io_Error, Bus_Low",
             Stat = Io_Error
             and then O.Last_Error (S) = Keel.OneWire.Bus_Low);
   end;

   ---------------------------------------------------------------
   --  DS18B20 Write Scratchpad on the fake: the written TH, TL and
   --  configuration come back on the next Read Scratchpad, CRC and
   --  all, and the conversion time follows the resolution
   ---------------------------------------------------------------
   declare
      Bus : aliased Keel.OneWire.Fake.Bus;
      H : aliased On_Wire.Host (Bus'Access);
      S : DS.One_Wire.Sensor (H'Access);
      A : constant Keel.OneWire.ROM_Code := ROM_Of (16#28#, 16#11#);
      C : constant Keel.OneWire.ROM_Code := ROM_Of (16#28#, 16#22#);
      TH, TL, Cfg : Keel.OneWire.Byte;
      T : Integer;
      Times : constant array (DS.Resolution) of Keel.Time.Time_Span :=
        [DS.Bits_9 => 93_750, DS.Bits_10 => 187_500,
         DS.Bits_11 => 375_000, DS.Bits_12 => 750_000];
      Configs : constant array (DS.Resolution) of Keel.OneWire.Byte :=
        [DS.Bits_9 => 16#1F#, DS.Bits_10 => 16#3F#,
         DS.Bits_11 => 16#5F#, DS.Bits_12 => 16#7F#];
   begin
      Keel.OneWire.Fake.Attach (Bus, A, 16#0197#);
      Keel.OneWire.Fake.Attach (Bus, C, -162);
      H.Open (Stat);
      DS.One_Wire.Open (S, A, Stat);
      Check ("DS18B20 power-on config is 12 bits (0x7F)",
             Stat = Ok and then DS.One_Wire.Resolution_Of (S) = DS.Bits_12);
      for R in DS.Resolution loop
         DS.One_Wire.Set_Resolution (S, R, Stat);
         Keel.OneWire.Fake.Scratchpad_Settings (Bus, A, TH, TL, Cfg);
         Check ("DS18B20 Set_Resolution" & R'Image
                & ": fake holds config" & Cfg'Image
                & ", alarms kept (75, 70)",
                Stat = Ok and then Cfg = Configs (R)
                and then TH = 75 and then TL = 70);
         --  Open again reads the scratchpad back from the device
         DS.One_Wire.Open (S, A, Stat);
         Check ("DS18B20 reopened at" & R'Image
                & ": scratchpad CRC good, resolution and time follow",
                Stat = Ok and then DS.One_Wire.Resolution_Of (S) = R
                and then DS.One_Wire.Conversion_Time (S) = Times (R));
      end loop;
      DS.One_Wire.Set_Alarm_Limits (S, -10, 40, Stat);
      Keel.OneWire.Fake.Scratchpad_Settings (Bus, A, TH, TL, Cfg);
      Check ("DS18B20 Set_Alarm_Limits writes TH 40, TL -10 (0xF6)",
             Stat = Ok and then TH = 40 and then TL = 16#F6#
             and then Cfg = 16#7F#);
      --  Match ROM addresses one device: the other keeps its own
      Keel.OneWire.Fake.Scratchpad_Settings (Bus, C, TH, TL, Cfg);
      Check ("DS18B20 the other device's scratchpad is untouched",
             TH = 75 and then TL = 70 and then Cfg = 16#7F#);
      --  0x0197 at 9 bits reads as 0x0190: 25.00 C, not 25.44 C
      DS.One_Wire.Set_Resolution (S, DS.Bits_9, Stat);
      DS.One_Wire.Start_Conversion (S, Stat);
      DS.One_Wire.Read_Temperature (S, T, Stat);
      Check ("DS18B20 9-bit reading masks the undefined bits: 25.00 C",
             Stat = Ok and then T = 2_500);
      DS.One_Wire.Set_Resolution (S, DS.Bits_12, Stat);
      DS.One_Wire.Read_Temperature (S, T, Stat);
      Check ("DS18B20 back at 12 bits: 25.44 C",
             Stat = Ok and then T = 2_544);
   end;

   ---------------------------------------------------------------
   --  WS2812: pure image and the chain on a fake transport
   ---------------------------------------------------------------
   declare
      I : WS.Image (3);
      Data : WS.Byte_Array (1 .. 9);
   begin
      WS.Set_Pixel (I, 1, (Red => 255, Green => 0, Blue => 0));
      WS.Set_Pixel (I, 3, (Red => 1, Green => 2, Blue => 3));
      WS.Encode (I, Data);
      Check ("WS2812 Encode: green, red, blue a pixel",
             Data = [0, 255, 0, 0, 0, 0, 2, 1, 3]);
      Check ("WS2812 Wire_Bits red -> 0x00FF00",
             WS.Wire_Bits (I, 1) = 16#00FF00#);
      WS.Set_Brightness (I, 128);
      Check ("WS2812 brightness 128 dims red to 128",
             WS.Wire_Bits (I, 1) = 16#008000#);
      WS.Clear (I);
      Check ("WS2812 Clear -> black",
             (for all P of I.Pixels => P = Px.Black));
   end;

   declare
      Line : aliased Fake_Strip.Strip;
      P : aliased On_Strip.Port (Line'Access);
      S : WS.LED_Strip.Strip (P'Access, 4);
      package L renames WS.LED_Strip;
   begin
      L.Update (S, Stat);
      Check ("WS2812 Update before Open -> Not_Open", Stat = Not_Open);
      P.Open (Stat);
      L.Set_Pixel (S, 2, (Red => 0, Green => 255, Blue => 16));
      L.Update (S, Stat);
      Check ("WS2812 Update sends 4 pixels, latches once",
             Stat = Ok and then Line.Latches = 1
             and then Line.Sent (1) = 0
             and then Line.Sent (2) = 16#FF0010#
             and then Line.Sent (4) = 0);
      L.Clear (S, (Red => 1, Green => 1, Blue => 1));
      Check ("WS2812 strip Clear (colour)",
             L.Pixel_Of (S, 4) = (Red => 1, Green => 1, Blue => 1));
      Line.Fail := True;
      L.Update (S, Stat);
      Check ("WS2812 transport failure -> Io_Error, no latch",
             Stat = Io_Error and then Line.Latches = 1);
   end;
end Sensor_Tests;
