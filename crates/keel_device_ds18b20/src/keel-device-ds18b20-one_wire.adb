--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.DS18B20.One_Wire
  with SPARK_Mode => Off
is
   package OW renames Keel.Device.One_Wire_Bus;

   --  Note how the bus failed
   procedure Note (S : in out Sensor; Stat : Status) is
   begin
      S.Last := (if Stat = Ok then Keel.OneWire.Ok
                 else OW.Last_Bus_Status (S.Bus.all));
   end Note;

   --  Address the device and send Command
   procedure Command (S : in out Sensor; C : Byte; Stat : out Status) is
   begin
      OW.Select_Device (S.Bus.all, S.ROM, Stat);
      if Stat = Ok then
         OW.Write_Byte (S.Bus.all, C, Stat);
      end if;
      Note (S, Stat);
   end Command;

   procedure Read_Pad
     (S : in out Sensor; Pad : out Scratchpad; Stat : out Status) is
   begin
      Pad := [others => 0];
      Command (S, Read_Scratchpad, Stat);
      if Stat = Ok then
         OW.Read (S.Bus.all, Pad, Stat);
         Note (S, Stat);
      end if;
      if Stat = Ok and then not Good (Pad) then
         S.Last := (if All_Zero (Pad) then Keel.OneWire.Bus_Low
                    else Keel.OneWire.CRC_Error);
         Stat := Io_Error;
      end if;
   end Read_Pad;

   procedure Load_Settings (S : in out Sensor; Stat : out Status) is
      Pad : Scratchpad;
   begin
      Read_Pad (S, Pad, Stat);
      if Stat = Ok then
         S.Res := Resolution_Of (Pad);
         S.Low := Low_Limit_Of (Pad);
         S.High := High_Limit_Of (Pad);
      end if;
   end Load_Settings;

   procedure Open (S : in out Sensor; ROM : ROM_Code; Stat : out Status)
   is
      Powered : Boolean;
   begin
      S.Opened := False;
      if not Valid (ROM) or else Family (ROM) /= Family_Code then
         Stat := Invalid_Config;
         return;
      end if;
      S.ROM := ROM;
      Load_Settings (S, Stat);
      if Stat = Ok then
         --  Read Power Supply: a parasite-powered part pulls the
         --  read slot low
         Command (S, Read_Power_Supply, Stat);
      end if;
      if Stat = Ok then
         OW.Read_Bit (S.Bus.all, Powered, Stat);
         Note (S, Stat);
         S.Parasite := not Powered;
      end if;
      S.Opened := Stat = Ok;
   end Open;

   procedure Open_First (S : in out Sensor; Stat : out Status) is
      Search : OW.Search_State := OW.Fresh_Search;
      ROM : ROM_Code;
      Found : Boolean;
   begin
      S.Opened := False;
      loop
         OW.Find_Next (S.Bus.all, Search, ROM, Found, Stat);
         Note (S, Stat);
         if Stat /= Ok then
            return;
         end if;
         if not Found then
            S.Last := Keel.OneWire.No_Device;
            Stat := Io_Error;
            return;
         end if;
         exit when Family (ROM) = Family_Code;
      end loop;
      Open (S, ROM, Stat);
   end Open_First;

   function Is_Open (S : Sensor) return Boolean is (S.Opened);
   function Address (S : Sensor) return ROM_Code is (S.ROM);
   function Is_Parasite_Powered (S : Sensor) return Boolean is
     (S.Parasite);
   function Last_Error (S : Sensor) return Keel.OneWire.Status is
     (S.Last);

   procedure Write_Settings
     (S : in out Sensor; Low, High : Alarm_Limit; R : Resolution;
      Stat : out Status) is
   begin
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Command (S, Write_Scratchpad, Stat);
      if Stat = Ok then
         OW.Write (S.Bus.all, Settings_Bytes (High, Low, R), Stat);
         Note (S, Stat);
      end if;
      if Stat = Ok then
         S.Res := R;
         S.Low := Low;
         S.High := High;
      end if;
   end Write_Settings;

   procedure Set_Resolution
     (S : in out Sensor; R : Resolution; Stat : out Status) is
   begin
      Write_Settings (S, S.Low, S.High, R, Stat);
   end Set_Resolution;

   procedure Set_Alarm_Limits
     (S : in out Sensor; Low, High : Alarm_Limit; Stat : out Status) is
   begin
      if Low > High then
         Stat := Invalid_Config;
      else
         Write_Settings (S, Low, High, S.Res, Stat);
      end if;
   end Set_Alarm_Limits;

   function Resolution_Of (S : Sensor) return Resolution is (S.Res);
   function Low_Alarm_Of (S : Sensor) return Alarm_Limit is (S.Low);
   function High_Alarm_Of (S : Sensor) return Alarm_Limit is (S.High);

   procedure Save (S : in out Sensor; Stat : out Status) is
   begin
      if not S.Opened then
         Stat := Not_Open;
      else
         --  The copy takes up to 10 ms; don't reset the bus before
         Command (S, Copy_Scratchpad, Stat);
      end if;
   end Save;

   procedure Recall (S : in out Sensor; Stat : out Status) is
      Done : Boolean := False;
   begin
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Command (S, Recall_E2, Stat);
      --  Read slots return 0 until the recall is done
      for N in 1 .. 1_000 loop
         exit when Stat /= Ok or else Done;
         OW.Read_Bit (S.Bus.all, Done, Stat);
         Note (S, Stat);
      end loop;
      if Stat = Ok then
         Load_Settings (S, Stat);
      end if;
   end Recall;

   procedure Start_Conversion (S : in out Sensor; Stat : out Status) is
   begin
      if not S.Opened then
         Stat := Not_Open;
      else
         Command (S, Convert_T, Stat);
      end if;
   end Start_Conversion;

   procedure Start_All
     (Bus : in out Keel.Device.One_Wire_Bus.One_Wire_Handle'Class;
      Stat : out Status) is
   begin
      OW.Select_All (Bus, Stat);
      if Stat = Ok then
         OW.Write_Byte (Bus, Convert_T, Stat);
      end if;
   end Start_All;

   function Conversion_Time (S : Sensor) return Keel.Time.Time_Span is
     (Conversion_Time (S.Res));

   procedure Is_Converting
     (S : in out Sensor; Busy : out Boolean; Stat : out Status)
   is
      Bit : Boolean;
   begin
      Busy := False;
      if not S.Opened then
         Stat := Not_Open;
      elsif S.Parasite then
         Stat := Not_Supported;
      else
         OW.Read_Bit (S.Bus.all, Bit, Stat);
         Note (S, Stat);
         Busy := Stat = Ok and then not Bit;
      end if;
   end Is_Converting;

   procedure Read_Raw
     (S : in out Sensor; Raw : out Raw_16; Stat : out Status)
   is
      Pad : Scratchpad;
   begin
      Raw := 0;
      if not S.Opened then
         Stat := Not_Open;
         return;
      end if;
      Read_Pad (S, Pad, Stat);
      if Stat = Ok then
         Raw := Temperature_Of (Pad);
      end if;
   end Read_Raw;

   procedure Read_Temperature
     (S : in out Sensor; Value : out Integer; Stat : out Status)
   is
      Raw : Raw_16;
   begin
      Value := 0;
      Read_Raw (S, Raw, Stat);
      if Stat = Ok then
         if Raw in Rated then
            Value := Hundredths (Raw);
         else
            Stat := Invalid_Config;
         end if;
      end if;
   end Read_Temperature;
end Keel.Device.DS18B20.One_Wire;
