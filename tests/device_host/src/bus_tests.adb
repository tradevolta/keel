--  SPDX-License-Identifier: Apache-2.0
--  The BME280 vectors come from the datasheet's own integer code
--  (BST-BME280-DS001-24, 4.2.3), compiled with GCC: the inputs below,
--  T 2508, 1257 and 3763 hundredths of a degree; pressure Q24.8
--  25767233, 26798577 and 31475294; humidity Q22.10 56317, 33622 and
--  91685. The first is also the pair commonly quoted from Bosch's
--  BMP280 example: 25.08 C and 100653 Pa.
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel;
with Keel.Time;
with Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Bus.I2C.Fake.Script;
with Keel.Bus.SPI;
with Keel.Bus.SPI.Fake;
with Keel.Device; use Keel.Device;
with Keel.Device.I2C_Bus;
with Keel.Device.I2C_Bus.Bus_Adapter;
with Keel.Device.SPI_Bus; use Keel.Device.SPI_Bus;
with Keel.Device.SPI_Bus.Bus_Adapter;
with Keel.Device.BME280; use Keel.Device.BME280;
with Keel.Device.BME280.I2C;
with Keel.Device.OLED;
with Keel.Device.OLED.SSD1306;
with Test_Models;

procedure Bus_Tests (Failures : in out Natural) is
   package Fake renames Keel.Bus.I2C.Fake;
   package Script renames Keel.Bus.I2C.Fake.Script;
   package SF renames Keel.Bus.SPI.Fake;
   package On_I2c is new Keel.Device.I2C_Bus.Bus_Adapter
     (Fake.Signature);
   package Spi_Sig is new Keel.Bus.SPI.Device_Signature
     (SF.Device, SF.Acquire, SF.Release, SF.Write, SF.Exchange,
      SF.Start_Stream, SF.Finish_Stream);
   package On_Spi is new Keel.Device.SPI_Bus.Bus_Adapter (Spi_Sig);
   use type Keel.Bus.I2C.Byte_Array;
   use type Keel.Bus.I2C.Status;
   use type Keel.Bus.I2C.Address;
   use type Keel.Time.Time_Span;
   use type Keel.Bus.SPI.Byte_Array;
   use type Keel.Bus.SPI.Settings;
   subtype Byte is Interfaces.Unsigned_8;
   subtype Byte_Array is Keel.Bus.I2C.Byte_Array;
   subtype Status is Keel.Device.Status;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   Empty : constant Byte_Array (1 .. 0) := [others => 0];
   Stat : Status;
   B : Byte;

   --  BME280: the calibration and three readings
   function LE (V : Integer) return Byte_Array is
     ([Byte ((if V < 0 then V + 65_536 else V) mod 256),
       Byte ((if V < 0 then V + 65_536 else V) / 256)]);

   Cal_1 : constant Byte_Array :=
     LE (27_504) & LE (26_435) & LE (-1_000) & LE (36_477)
     & LE (-10_685) & LE (3_024) & LE (2_855) & LE (140) & LE (-7)
     & LE (15_500) & LE (-14_600) & LE (6_000) & [0, 75];
   --  H2 362, H3 0, H4 313 and H5 50 packed in 0xE4 .. 0xE6, H6 30
   Cal_2 : constant Byte_Array :=
     LE (362) & [0, 19, 16#29#, 3, 30];

   type Vector is record
      T_Adc, P_Adc, H_Adc : Natural;
      T : Integer;
      P_Q : Long_Long_Integer;
      H_Q : Natural;
   end record;
   Vectors : constant array (1 .. 3) of Vector :=
     [(519_888, 415_148, 30_000, 2_508, 25_767_233, 56_317),
      (480_000, 380_000, 26_000, 1_257, 26_798_577, 33_622),
      (560_000, 300_000, 36_000, 3_763, 31_475_294, 91_685)];

   function Data_Of (V : Vector) return Byte_Array is
     ([Byte (V.P_Adc / 4_096), Byte (V.P_Adc / 16 mod 256),
       Byte (V.P_Adc mod 16 * 16),
       Byte (V.T_Adc / 4_096), Byte (V.T_Adc / 16 mod 256),
       Byte (V.T_Adc mod 16 * 16),
       Byte (V.H_Adc / 256), Byte (V.H_Adc mod 256)]);

   function Matches (R : Reading; V : Vector) return Boolean is
     (R.Temperature_Valid and then R.Pressure_Valid
      and then R.Humidity_Valid
      and then R.Temperature = V.T
      and then R.Pressure = To_Pascals (V.P_Q)
      and then R.Humidity = To_Centi_Percent (V.H_Q));
begin
   --  I2C handle, against a script
   declare
      Bus : aliased Fake.Controller;
      Dev : aliased On_I2c.Device (Bus'Access);
      Two : Byte_Array (0 .. 1);
      Big : Byte_Array (0 .. 255);
   begin
      Fake.Reset_Bus;
      Fake.Open (Bus);
      Dev.Write ([1], Stat);
      Check ("I2c: Write before Open -> Not_Open", Stat = Not_Open);
      Dev.Open ((Device_Address => 16#40#), Stat);
      Check ("I2c: Open -> Ok", Stat = Ok);
      Dev.Open ((Device_Address => 16#41#), Stat);
      Check ("I2c: Open twice -> In_Use", Stat = In_Use);
      Check ("I2c: settings kept",
             Keel.Device.I2C_Bus.Settings_Of (Dev)
               .Device_Address = 16#40#);
      Script.Attach (16#40#);
      Script.Expect_Write ([1, 2]);
      Script.Expect_Write ([5]);
      Script.Expect_Read ([9]);
      Script.Expect_Write ([16#10#]);
      Script.Expect_Read ([16#AA#, 16#BB#]);
      Script.Expect_Nack;
      Dev.Write ([1, 2], Stat);
      Check ("I2c: Write", Stat = Ok);
      Keel.Device.I2C_Bus.Write_Byte (Dev, 5, Stat);
      Check ("I2c: Write_Byte", Stat = Ok);
      Keel.Device.I2C_Bus.Read_Byte (Dev, B, Stat);
      Check ("I2c: Read_Byte", Stat = Ok and then B = 9);
      Dev.Write_Read ([16#10#], Two, Stat);
      Check ("I2c: Write_Read",
             Stat = Ok and then Two = [16#AA#, 16#BB#]);
      Dev.Write ([7], Stat);
      Check ("I2c: no acknowledge -> Io_Error, No_Device",
             Stat = Io_Error
             and then Keel.Device.I2C_Bus.Last_Bus_Status (Dev)
                        = Keel.Bus.I2C.No_Device);
      Check ("I2c: script done: " & Script.Problem, Script.Done);
      Dev.Write (Empty, Stat);
      Check ("I2c: empty Write -> Invalid_Config",
             Stat = Invalid_Config);
      Dev.Read (Big, Stat);
      Check ("I2c: 256-byte Read -> Invalid_Config",
             Stat = Invalid_Config);
      Dev.Write_Read (Big (0 .. 199), Big (0 .. 99), Stat);
      Check ("I2c: Write_Read over 255 bytes -> Invalid_Config",
             Stat = Invalid_Config);
      Dev.Close;
      Check ("I2c: Close", not Keel.Device.I2C_Bus.Is_Open (Dev));
   end;

   --  SPI handle, on the fake bus with a device that inverts
   declare
      Setup : constant Keel.Device.SPI_Bus.Settings :=
        (Chip_Select_Line => 5, Mode => Mode3,
         Clock_Frequency => 2_000_000, others => <>);
      Chip : aliased SF.Device (CS => 5);
      Other : aliased SF.Device (CS => 6);
      Dev : aliased On_Spi.Device (Chip'Access);
      Three : Keel.Bus.SPI.Byte_Array (0 .. 2);
      S : Keel.Status;
   begin
      SF.Reset_Bus;
      SF.Respond (Test_Models.Invert'Access);
      SF.Attach (Chip, To_Bus_Settings (Setup), S);
      SF.Attach (Other, (Mode => 0, Max_Rate => 1_000_000), S);
      Check ("Spi: To_Bus_Settings mode 3, 2 MHz",
             To_Bus_Settings (Setup) = (3, 2_000_000));
      Dev.Open ((Setup with delta Ordering => Lsb_First), Stat);
      Check ("Spi: Lsb_First -> Not_Supported", Stat = Not_Supported);
      Dev.Open ((Setup with delta Data_Bit_Length => 16), Stat);
      Check ("Spi: 16-bit frames -> Not_Supported",
             Stat = Not_Supported);
      Dev.Write ([1], Stat);
      Check ("Spi: Write before Open -> Not_Open", Stat = Not_Open);
      Dev.Open (Setup, Stat);
      Check ("Spi: Open -> Ok", Stat = Ok);
      Dev.Transfer ([1, 2, 3], Three, Stat);
      Check ("Spi: Transfer",
             Stat = Ok and then Three = [16#FE#, 16#FD#, 16#FC#]);
      Check ("Spi: bus released after", not SF.Holds (Chip));
      Dev.Transfer ([1, 2], Three, Stat);
      Check ("Spi: lengths differ -> Invalid_Config",
             Stat = Invalid_Config);
      Dev.Read (Three, Stat);
      Check ("Spi: Read sends zeros",
             Stat = Ok and then Three = [16#FF#, 16#FF#, 16#FF#]);
      Keel.Device.SPI_Bus.Read_Byte (Dev, B, Stat);
      Check ("Spi: Read_Byte", Stat = Ok and then B = 16#FF#);
      Dev.Write ([16#9F#, 0], Stat);
      Check ("Spi: Write", Stat = Ok);
      SF.Acquire (Other, S);
      Dev.Write ([1], Stat);
      Check ("Spi: bus held by another -> In_Use", Stat = In_Use);
      SF.Release (Other);
      Check ("Spi: frames counted", SF.Statistics.Frames = 9);
   end;

   --  BME280 on a register file, then on a script
   declare
      Bus : aliased Fake.Controller;
      Dev : aliased On_I2c.Device (Bus'Access);
      Sensor : BME280.I2C.Sensor (Dev'Access);
      R : Reading;
      Measuring : Boolean;
   begin
      Fake.Reset_Bus;
      Fake.Open (Bus);
      Fake.Attach_Registers (16#77#);
      Fake.Poke (16#77#, Reg_Id, [16#58#]);
      Dev.Open ((Device_Address => Default_I2C_Address), Stat);
      BME280.I2C.Open (Sensor, Stat);
      Check ("BME280: id 0x58 (a BMP280) -> Not_Supported",
             Stat = Not_Supported
             and then not BME280.I2C.Is_Open (Sensor));
      Fake.Poke (16#77#, Reg_Id, [Bme280_Id]);
      Fake.Poke (16#77#, Reg_Calib_1, Cal_1);
      Fake.Poke (16#77#, Reg_Calib_2, Cal_2);
      BME280.I2C.Read (Sensor, R, Stat);
      Check ("BME280: Read before Open -> Not_Open", Stat = Not_Open);
      BME280.I2C.Open (Sensor, Stat);
      Check ("BME280: Open -> Ok", Stat = Ok);
      Check ("BME280: asleep, x1 sampling: ctrl_meas 0x24",
             Fake.Peek (16#77#, Reg_Ctrl_Meas) = 16#24#
             and then Fake.Peek (16#77#, Reg_Ctrl_Hum) = 1
             and then Fake.Peek (16#77#, Reg_Config) = 0);
      Check ("BME280: measurement 9.3 ms",
             BME280.I2C.Measurement_Duration (Sensor) = 9_300);
      for J in Vectors'Range loop
         Fake.Poke (16#77#, Reg_Data, Data_Of (Vectors (J)));
         BME280.I2C.Read (Sensor, R, Stat);
         Check ("BME280: vector" & J'Image & ":" & R.Temperature'Image
                & R.Pressure'Image & R.Humidity'Image,
                Stat = Ok and then Matches (R, Vectors (J)));
      end loop;
      BME280.I2C.Set_Pressure_Sampling (Sensor, Skipped);
      BME280.I2C.Set_Humidity_Sampling
        (Sensor, Keel.Device.BME280.Standard_Resolution);
      BME280.I2C.Set_Filter_Mode (Sensor, X4);
      BME280.I2C.Set_Standby_Time (Sensor, Ms1000);
      Check ("BME280: duration, T x1, P off, H x4",
             BME280.I2C.Measurement_Duration (Sensor)
               = 1_250 + 2_300 + 9_200 + 575);
      BME280.I2C.Set_Power_Mode (Sensor, Normal, Stat);
      Check ("BME280: normal mode writes ctrl_hum, config, ctrl_meas",
             Stat = Ok
             and then Fake.Peek (16#77#, Reg_Ctrl_Hum) = 3
             and then Fake.Peek (16#77#, Reg_Config) = 2#101_010_00#
             and then Fake.Peek (16#77#, Reg_Ctrl_Meas)
                      = 2#001_000_11#);
      BME280.I2C.Read (Sensor, R, Stat);
      Check ("BME280: skipped pressure is not valid",
             Stat = Ok and then R.Temperature_Valid
             and then not R.Pressure_Valid and then R.Humidity_Valid);
      BME280.I2C.Set_Pressure_Sampling (Sensor, Ultra_Low_Power);
      BME280.I2C.Set_Humidity_Sampling (Sensor, Ultra_Low_Power);
      BME280.I2C.Set_Filter_Mode (Sensor, Off);
      BME280.I2C.Set_Standby_Time (Sensor, Ms0_5);

      --  A forced measurement, transfer by transfer
      Script.Attach (16#77#);
      Script.Expect_Write ([Reg_Ctrl_Hum, 16#01#]);
      Script.Expect_Write ([Reg_Config, 16#00#]);
      Script.Expect_Write ([Reg_Ctrl_Meas, 16#25#]);
      Script.Expect_Write ([Reg_Status]);
      Script.Expect_Read ([16#08#]);
      Script.Expect_Write ([Reg_Data]);
      Script.Expect_Read (Data_Of (Vectors (1)));
      Script.Expect_Nack;
      BME280.I2C.Set_Power_Mode (Sensor, Forced, Stat);
      Check ("BME280: forced mode", Stat = Ok);
      BME280.I2C.Read_Status (Sensor, Measuring, Stat);
      Check ("BME280: measuring", Stat = Ok and then Measuring);
      BME280.I2C.Read (Sensor, R, Stat);
      Check ("BME280: burst read, vector 1",
             Stat = Ok and then Matches (R, Vectors (1)));
      BME280.I2C.Read (Sensor, R, Stat);
      Check ("BME280: no acknowledge -> Io_Error, nothing valid",
             Stat = Io_Error and then not R.Temperature_Valid);
      Check ("BME280: script done: " & Script.Problem, Script.Done);
   end;

   --  SSD1306 on a model of the controller
   declare
      use Keel.Device.OLED;
      use type Test_Models.Ram_Array;
      Bus : aliased Fake.Controller;
      Dev : aliased On_I2c.Device (Bus'Access);
      Screen : SSD1306.Screen (Dev'Access);
      Same : Boolean;
      Before : Frame_Buffer;
   begin
      Fake.Reset_Bus;
      Fake.Open (Bus, 400_000);
      Test_Models.Reset_Oled;
      Fake.Attach_Model
        (16#3C#, Test_Models.Oled_Write'Access,
         Test_Models.Oled_Read'Access);
      SSD1306.Flush (Screen, Stat);
      Check ("SSD1306: Flush before Open -> Not_Open",
             Stat = Not_Open);
      Dev.Open
        ((Device_Address => Keel.Device.OLED.Default_I2C_Address),
         Stat);
      SSD1306.Open (Screen, Stat);
      Check ("SSD1306: Open -> Ok", Stat = Ok);
      Same := Test_Models.Command_Count = Init_Sequence'Length;
      for J in Init_Sequence'Range loop
         Same := Same
           and then Test_Models.Commands (J + 1) = Init_Sequence (J);
      end loop;
      Check ("SSD1306: the 25-byte start-up sequence", Same);
      Check ("SSD1306: in one transfer",
             Fake.Statistics.Transfers = 1);
      SSD1306.Draw_String (Screen, 0, 0, "A");
      SSD1306.Draw_Pixel (Screen, 127, 63);
      SSD1306.Draw_Horizontal_Line (Screen, 120, 8, 20);
      Before := SSD1306.Buffer_Of (Screen);
      SSD1306.Draw_Pixel (Screen, 200, -3);
      SSD1306.Draw_String (Screen, 125, 60, "WWW");
      SSD1306.Draw_String (Screen, -4, 40, "");
      Check ("SSD1306: off-screen drawing is clipped",
             SSD1306.Buffer_Of (Screen) (0 .. 900)
               = Before (0 .. 900));
      SSD1306.Flush (Screen, Stat);
      Check ("SSD1306: Flush -> Ok", Stat = Ok);
      Check ("SSD1306: window then eight pages",
             Fake.Statistics.Transfers = 1 + 1 + 8
             and then Test_Models.Command_Count = 25 + 6);
      Same := True;
      for J in Buffer_Index loop
         Same := Same
           and then Test_Models.Ram (J)
                    = SSD1306.Buffer_Of (Screen) (J);
      end loop;
      Check ("SSD1306: the panel RAM is the frame buffer", Same);
      Check ("SSD1306: 'A' column 0 is 0x7C, column 2 0x13",
             Test_Models.Ram (0) = 16#7C#
             and then Test_Models.Ram (2) = 16#13#
             and then Test_Models.Ram (7) = 0);
      Check ("SSD1306: pixel (127, 63) is bit 7 of byte 1023",
             (Test_Models.Ram (1023) and 16#80#) = 16#80#);
      Check ("SSD1306: line on row 8 is bit 0 of page 1",
             Test_Models.Ram (128 + 120) = 1
             and then Test_Models.Ram (128 + 127) = 1
             and then Test_Models.Ram (128 + 119) = 0);
      SSD1306.Clear (Screen);
      SSD1306.Flush (Screen, Stat);
      Check ("SSD1306: cleared",
             Stat = Ok
             and then Test_Models.Ram
                      = Test_Models.Ram_Array'(others => 0));
   end;
end Bus_Tests;
