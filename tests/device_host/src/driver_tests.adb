--  SPDX-License-Identifier: Apache-2.0
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel.Bus.I2C;
with Keel.Time;
with Keel.Bus.I2C.Fake;
with Keel.Drivers;
with Keel.Device; use Keel.Device;
with Keel.Device.I2C_Bus.Bus_Adapter;
with Keel.Device.SHT4x;
with Keel.Device.SHT4x.I2C;
with Keel.Device.VEML7700;
with Keel.Device.VEML7700.I2C;
with Keel.Device.INA219; use Keel.Device.INA219;
with Keel.Device.INA219.I2C;
with Keel.Device.EEPROM_24LC;
with Keel.Device.EEPROM_24LC.I2C;
with Models;
with Model_24LC;

package body Driver_Tests is
   package Fake renames Keel.Bus.I2C.Fake;
   package On_Fake is new Keel.Device.I2C_Bus.Bus_Adapter (Fake.Signature);
   package On_24LC is
     new Keel.Device.I2C_Bus.Bus_Adapter (Model_24LC.Sig);
   package EE is new Keel.Device.EEPROM_24LC.I2C
     (Model_24LC.Timer, Keel.Device.EEPROM_24LC.Part_24LC32A.Size,
      Keel.Device.EEPROM_24LC.Part_24LC32A.Page);
   use type Keel.Drivers.Reading_Status;
   use type Keel.Time.Time_Span;
   use type Keel.Device.EEPROM_24LC.Part;
   subtype Byte is Keel.Bus.I2C.Byte;
   subtype Byte_Array is Keel.Bus.I2C.Byte_Array;
   subtype Device_Address is Keel.Bus.I2C.Device_Address;
   use type Keel.Bus.I2C.Byte_Array;

   --  INA219: six 16-bit registers behind a pointer (SBOS448G 8.5.1)
   INA_Regs : array (Byte range 0 .. 5) of Natural :=
     [0 => 16#399F#, others => 0];
   INA_Pointer : Byte := 0;

   procedure INA_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
   begin
      Ack := Data'Length >= 1 and then Data (Data'First) <= 5;
      if not Ack then
         return;
      end if;
      INA_Pointer := Data (Data'First);
      if Data'Length = 3 then
         INA_Regs (INA_Pointer) :=
           Natural (Data (Data'First + 1)) * 256
           + Natural (Data (Data'First + 2));
         if INA_Pointer = 0 and then INA_Regs (0) >= 16#8000# then
            INA_Regs := [0 => 16#399F#, others => 0];
         end if;
      end if;
   end INA_Write;

   procedure INA_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
      V : constant Natural := INA_Regs (INA_Pointer);
   begin
      Data := [others => 0];
      Data (Data'First) := Byte (V / 256);
      if Data'Length > 1 then
         Data (Data'First + 1) := Byte (V mod 256);
      end if;
      Ack := True;
   end INA_Read;

   procedure Run (Failures : in out Natural) is
      procedure Check (Name : String; OK : Boolean) is
      begin
         Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
         if not OK then
            Failures := Failures + 1;
         end if;
      end Check;
      Stat : Keel.Device.Status;
      Bus : aliased Fake.Controller;
   begin
      Fake.Open (Bus);

      ---------------------------------------------------------------
      --  SHT4x
      ---------------------------------------------------------------
      declare
         package S4 renames Keel.Device.SHT4x.I2C;
         D : aliased On_Fake.Device (Bus'Access);
         S : S4.Sensor (D'Access);
         R : Keel.Device.SHT4x.Reading;
         Tries : Natural := 0;
      begin
         Fake.Reset_Bus;
         Fake.Attach_Model (16#44#, Models.SHT_Write'Access,
                            Models.SHT_Read'Access);
         S4.Open (S, Stat);
         Check ("SHT4x on a closed handle -> Not_Open", Stat = Not_Open);
         D.Open ((Device_Address => 16#44#), Stat);
         S4.Open (S, Stat);
         Check ("SHT4x Open reads serial 0x12345678",
                Stat = Ok and then S4.Is_Open (S)
                and then S4.Serial_Number_Of (S) = 16#1234_5678#);
         Models.SHT_Busy := 2;
         Models.SHT_Bad_CRC := False;
         S4.Start_Measurement (S, Stat);
         Check ("SHT4x Start_Measurement -> measuring",
                Stat = Ok and then S4.Is_Measuring (S));
         loop
            S4.Read_Measurement (S, R, Stat);
            exit when Stat /= Not_Ready or else Tries = 5;
            Tries := Tries + 1;
         end loop;
         Check ("SHT4x two Not_Ready, then 25.00 C and 56.50 %RH",
                Tries = 2 and then Stat = Ok
                and then R.Temperature = 2_500
                and then R.Humidity = 5_650);
         Models.SHT_Busy := 0;
         Models.SHT_Bad_CRC := True;
         S4.Start_Measurement (S, Stat);
         S4.Read_Measurement (S, R, Stat);
         Check ("SHT4x spoiled CRC -> Io_Error, Last_Error Bad_CRC",
                Stat = Io_Error
                and then S4.Last_Error (S) = Keel.Drivers.Bad_CRC
                and then R.Temperature = 0);
         Models.SHT_Bad_CRC := False;
         S4.Reset (S, Stat);
         Check ("SHT4x Reset sends 0x94 and closes",
                Stat = Ok and then not S4.Is_Open (S));
      end;
      declare
         package S4 renames Keel.Device.SHT4x.I2C;
         D : aliased On_Fake.Device (Bus'Access);
         S : S4.Sensor (D'Access);
      begin
         D.Open ((Device_Address => 16#45#), Stat);
         S4.Open (S, Stat);
         Check ("SHT4x nothing at 0x45 -> Io_Error, No_Device",
                Stat = Io_Error
                and then S4.Last_Error (S) = Keel.Drivers.No_Device);
      end;

      ---------------------------------------------------------------
      --  VEML7700
      ---------------------------------------------------------------
      declare
         package V renames Keel.Device.VEML7700.I2C;
         D : aliased On_Fake.Device (Bus'Access);
         S : V.Sensor (D'Access);
         R : Keel.Device.VEML7700.Reading;
         Done : Boolean := False;
         Steps : Natural := 0;
      begin
         Fake.Reset_Bus;
         Fake.Attach_Registers (16#10#);
         D.Open
           ((Device_Address => Keel.Device.VEML7700.Default_I2C_Address),
            Stat);
         V.Open (S, Stat);
         Check ("VEML7700 wrong id -> Not_Supported",
                Stat = Not_Supported and then not V.Is_Open (S));
         Fake.Detach (16#10#);
         Fake.Attach_Model (16#10#, Models.VEML_Write'Access,
                            Models.VEML_Read'Access);
         V.Open (S, Stat);
         Check ("VEML7700 Open: id 0x81, powered on",
                Stat = Ok and then Models.VEML_Conf = 16#1000#);
         Models.VEML_Light := 300_000;
         while not Done and then Steps < 12 loop
            V.Read_Step (S, R, Done, Stat);
            Steps := Steps + 1;
            exit when Stat /= Ok;
         end loop;
         Check ("VEML7700 300 lx within 3 %, in steps"
                & Steps'Image,
                Stat = Ok and then Done
                and then abs (R.Illuminance - 300_000) * 100
                         <= 300_000 * 3);
         Check ("VEML7700 Wait_Time past the integration",
                V.Wait_Time (S) > 2_500);
      end;

      ---------------------------------------------------------------
      --  INA219
      ---------------------------------------------------------------
      Check ("INA219 default Settings -> 0x399F",
             Config_Word ((others => <>)) = 16#399F#);
      Check ("INA219 16 V, 40 mV, 128 samples, 9 bits, shunt continuous",
             Config_Word ((Bus_Range => Range_16V,
                           Gain => Plus_Minus_40mV,
                           Bus_ADC => Samples_128, Shunt_ADC => Bits_9,
                           Mode => Shunt_Continuous)) = 16#0785#);
      declare
         package N renames Keel.Device.INA219.I2C;
         D : aliased On_Fake.Device (Bus'Access);
         S : N.Sensor (D'Access);
         MV, UW : Natural;
         UV, UA : Integer;
      begin
         Fake.Reset_Bus;
         Fake.Attach_Model (16#40#, INA_Write'Access, INA_Read'Access);
         D.Open ((Device_Address => Default_I2C_Address), Stat);
         N.Open (S, (Bus_Range => Range_16V, others => <>), Stat);
         Check ("INA219 Open writes the settings (0x199F)",
                Stat = Ok and then INA_Regs (0) = 16#199F#
                and then N.Settings_Of (S).Bus_Range = Range_16V);
         INA_Regs (2) := 825 * 8 + 2;
         N.Read_Bus_Voltage (S, MV, Stat);
         Check ("INA219 bus 825 x 4 mV -> 3300 mV",
                Stat = Ok and then MV = 3_300);
         INA_Regs (1) := 16#FC18#;
         N.Read_Shunt_Voltage (S, UV, Stat);
         Check ("INA219 shunt -1000 x 10 uV -> -10000 uV",
                Stat = Ok and then UV = -10_000);
         N.Read_Current (S, UA, Stat);
         Check ("INA219 current before calibration -> Invalid_Config",
                Stat = Invalid_Config);
         N.Set_Calibration (S, 100, 100, Stat);
         Check ("INA219 calibration 100 uA, 100 mOhm -> 4096",
                Stat = Ok and then INA_Regs (5) = 4_096
                and then N.Calibration_Of (S) = 4_096);
         INA_Regs (4) := 1_000;
         INA_Regs (3) := 50;
         N.Read_Current (S, UA, Stat);
         N.Read_Power (S, UW, Stat);
         Check ("INA219 1000 x 100 uA, 50 x 2 mW",
                Stat = Ok and then UA = 100_000 and then UW = 100_000);
         N.Reset (S, Stat);
         Check ("INA219 Reset -> defaults, uncalibrated",
                Stat = Ok and then INA_Regs (0) = 16#399F#
                and then not N.Is_Calibrated (S));
         Fake.Detach (16#40#);
         N.Read_Bus_Voltage (S, MV, Stat);
         Check ("INA219 gone -> Io_Error", Stat = Io_Error);
      end;

      ---------------------------------------------------------------
      --  24LC EEPROM
      ---------------------------------------------------------------
      Check ("24LC parts: 24LC256 is 32 KiB in 64-byte pages",
             Keel.Device.EEPROM_24LC.Part_24LC256 = (32_768, 64)
             and then Keel.Device.EEPROM_24LC.In_Range (4_096, 4_000, 96)
             and then not Keel.Device.EEPROM_24LC.In_Range
                            (4_096, 4_001, 96));
      declare
         P : aliased Model_24LC.Controller;
         D : aliased On_24LC.Device (P'Access);
         M : EE.Memory (D'Access);
         Data : Byte_Array (0 .. 39);
         Back : Byte_Array (0 .. 199);
         B : Byte;
         Pages : Natural;
      begin
         Model_24LC.Present := True;
         D.Open ((Device_Address => 16#50#), Stat);
         EE.Open (M, Stat);
         Check ("24LC Open, 4096 bytes in 32-byte pages",
                Stat = Ok and then EE.Size_Of (M) = 4_096
                and then EE.Page_Size_Of (M) = 32);
         for I in Data'Range loop
            Data (I) := Byte (I + 1);
         end loop;
         Pages := Model_24LC.Page_Writes;
         EE.Write (M, 20, Data, Stat);
         Check ("24LC 40 bytes at 20 -> two page writes",
                Stat = Ok and then Model_24LC.Page_Writes = Pages + 2
                and then Model_24LC.Memory (20 .. 59) = Data);
         Model_24LC.Memory (100 .. 299) := [others => 16#5A#];
         EE.Read (M, 0, Back, Stat);
         Check ("24LC 200-byte read in two pieces",
                Stat = Ok and then Back (20 .. 59) = Data
                and then Back (100 .. 199) = [100 .. 199 => 16#5A#]);
         EE.Write_Byte (M, 4_095, 16#A5#, Stat);
         EE.Read_Byte (M, 4_095, B, Stat);
         Check ("24LC last byte", Stat = Ok and then B = 16#A5#);
         EE.Read (M, 4_000, Back, Stat);
         Check ("24LC past the end -> Invalid_Config",
                Stat = Invalid_Config);
         Model_24LC.Present := False;
         EE.Open (M, Stat);
         Check ("24LC absent -> Io_Error, not open",
                Stat = Io_Error and then not EE.Is_Open (M));
         Model_24LC.Present := True;
      end;
   end Run;
end Driver_Tests;
