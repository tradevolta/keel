--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.DS18B20.One_Wire (experimental): a DS18B20 on any
--  Keel.Device.One_Wire_Bus handle, after nanoFramework's
--  Iot.Device.Ds18b20. Open takes the device's ROM code (from
--  Keel.Device.One_Wire_Bus.Find_Next) or, with Open_First, finds the
--  first DS18B20 on the bus; either reads the scratchpad (resolution,
--  alarm limits) and the power supply. Every scratchpad read is
--  checked with the proved CRC-8.
--
--  A measurement: Start_Conversion (or Start_All for every device at
--  once), wait Conversion_Time (or poll Is_Converting on an
--  externally powered part), Read_Temperature.
--
--  Parasite power: the part needs a strong pull-up during a
--  conversion and a Copy_Scratchpad (datasheet, Powering the
--  DS18B20). No Keel bus drives one yet, so wire VDD to 3V3.
with Keel.Device.One_Wire_Bus;

package Keel.Device.DS18B20.One_Wire
  with SPARK_Mode => Off
is
   type Sensor
     (Bus : not null access Keel.Device.One_Wire_Bus.One_Wire_Handle'Class)
   is limited private;

   --  Invalid_Config: the ROM code's CRC is bad or its family isn't
   --  0x28. Io_Error: the bus failed; Last_Error says how
   --  (No_Device, CRC_Error, Bus_Low, Timeout).
   procedure Open (S : in out Sensor; ROM : ROM_Code; Stat : out Status);
   --  Io_Error with Last_Error No_Device: no DS18B20 on the bus
   procedure Open_First (S : in out Sensor; Stat : out Status);
   function Is_Open (S : Sensor) return Boolean;
   function Address (S : Sensor) return ROM_Code;
   function Is_Parasite_Powered (S : Sensor) return Boolean;
   function Last_Error (S : Sensor) return Keel.OneWire.Status;

   --  TemperatureResolution, TemperatureHighAlarm/LowAlarm: written
   --  to the scratchpad at once (ConfigurationWrite); Save copies it
   --  to the EEPROM, Recall copies it back (ConfigurationRead with
   --  restore). Invalid_Config: Low > High.
   procedure Set_Resolution
     (S : in out Sensor; R : Resolution; Stat : out Status);
   procedure Set_Alarm_Limits
     (S : in out Sensor; Low, High : Alarm_Limit; Stat : out Status);
   function Resolution_Of (S : Sensor) return Resolution;
   function Low_Alarm_Of (S : Sensor) return Alarm_Limit;
   function High_Alarm_Of (S : Sensor) return Alarm_Limit;
   procedure Save (S : in out Sensor; Stat : out Status);
   procedure Recall (S : in out Sensor; Stat : out Status);

   --  Convert T on this device, or on every device (Skip ROM)
   procedure Start_Conversion (S : in out Sensor; Stat : out Status);
   procedure Start_All
     (Bus : in out Keel.Device.One_Wire_Bus.One_Wire_Handle'Class;
      Stat : out Status);
   function Conversion_Time (S : Sensor) return Keel.Time.Time_Span;

   --  Read slots return 0 while converting. Not_Supported on a
   --  parasite-powered part, which can't answer.
   procedure Is_Converting
     (S : in out Sensor; Busy : out Boolean; Stat : out Status);

   --  TryReadTemperature: hundredths of a degree C. Io_Error with
   --  Last_Error CRC_Error or Bus_Low: the scratchpad was damaged;
   --  Invalid_Config: a value outside -55 .. +125 C.
   procedure Read_Temperature
     (S : in out Sensor; Value : out Integer; Stat : out Status);
   --  The masked register, sixteenths of a degree
   procedure Read_Raw
     (S : in out Sensor; Raw : out Raw_16; Stat : out Status);

private
   type Sensor
     (Bus : not null access Keel.Device.One_Wire_Bus.One_Wire_Handle'Class)
   is limited record
      Opened : Boolean := False;
      ROM : ROM_Code := [others => 0];
      Parasite : Boolean := False;
      Res : Resolution := Bits_12;
      Low, High : Alarm_Limit := 0;
      Last : Keel.OneWire.Status := Keel.OneWire.Ok;
   end record;
end Keel.Device.DS18B20.One_Wire;
