--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.DS18B20 (experimental): the parts of Analog Devices'
--  (formerly Maxim's) DS18B20 1-Wire thermometer that need no bus,
--  after nanoFramework's Iot.Device.Ds18b20: the function commands,
--  the resolution and its configuration byte and conversion time, the
--  alarm limits, and the decoding of the nine-byte scratchpad. From
--  the DS18B20 datasheet, 19-7487, Rev 6, 7/19. The scratchpad's
--  CRC is Keel.OneWire.CRC8, proved against its definition. Proved
--  with SPARK.
with Keel.OneWire; use Keel.OneWire;
with Keel.Time;

package Keel.Device.DS18B20
  with Pure, SPARK_Mode
is
   --  The family code, the first byte of every DS18B20's ROM code
   Family_Code : constant Byte := 16#28#;

   --  Function commands (datasheet, DS18B20 Function Command Set)
   Convert_T : constant Byte := 16#44#;
   Write_Scratchpad : constant Byte := 16#4E#;
   Read_Scratchpad : constant Byte := 16#BE#;
   Copy_Scratchpad : constant Byte := 16#48#;
   Recall_E2 : constant Byte := 16#B8#;
   Read_Power_Supply : constant Byte := 16#B4#;
   --  The ROM command that finds only devices in alarm
   Alarm_Search : constant Byte := 16#EC#;

   --  TemperatureResolution: R1 R0 is its position (Table 2):
   --  9 bits (0.5 C) to 12 bits (0.0625 C), the power-on default
   type Resolution is (Bits_9, Bits_10, Bits_11, Bits_12);

   --  The configuration register: 0 R1 R0 1 1 1 1 1 (Figure 10)
   function Config_Byte (R : Resolution) return Byte is
     (Byte (Resolution'Pos (R)) * 32 + 16#1F#);

   function Resolution_Of (Config : Byte) return Resolution is
     (Resolution'Val ((Config / 32) mod 4));

   --  The longest conversion, in microseconds (Table 2): 93.75,
   --  187.5, 375 and 750 ms
   function Conversion_Time (R : Resolution) return Keel.Time.Time_Span
   is (Keel.Time.Time_Span (93_750 * 2 ** Resolution'Pos (R)))
     with Post => Conversion_Time'Result in 93_750 .. 750_000;

   --  The temperature register, in sixteenths of a degree, two's
   --  complement (Figure 4)
   subtype Raw_16 is Integer range -32_768 .. 32_767;
   --  What the part measures: -55 to +125 degrees C
   subtype Rated is Raw_16 range -880 .. 2_000;
   --  What it holds from power-on until a conversion: +85 degrees C
   Power_On_Value : constant Raw_16 := 16#0550#;

   function To_Raw_16 (Lsb, Msb : Byte) return Raw_16 is
     (if Msb >= 128
      then Integer (Msb) * 256 + Integer (Lsb) - 65_536
      else Integer (Msb) * 256 + Integer (Lsb));

   --  Below 12 bits the low bits are undefined: bit 0 at 11 bits,
   --  bits 1 and 0 at 10, bits 2, 1 and 0 at 9 (Figure 4's notes).
   --  Clear them.
   function Masked (Raw : Raw_16; R : Resolution) return Raw_16 is
     (case R is
        when Bits_9 => Raw - Raw mod 8,
        when Bits_10 => Raw - Raw mod 4,
        when Bits_11 => Raw - Raw mod 2,
        when Bits_12 => Raw)
     with Post => Masked'Result <= Raw
                  and then Masked'Result > Raw - 8;

   --  Raw in hundredths of a degree, rounded half away from zero
   --  (the same arithmetic as Keel.Drivers.DS18B20.Hundredths)
   function Hundredths (Raw : Rated) return Integer is
     (if Raw >= 0 then (Raw * 25 + 2) / 4
      else -((2 - Raw * 25) / 4))
     with Post => Hundredths'Result in -5_500 .. 12_500;

   --  TH and TL: whole degrees, two's complement (Figure 3)
   subtype Alarm_Limit is Integer range -128 .. 127;
   function To_Limit (B : Byte) return Alarm_Limit is
     (if B >= 128 then Integer (B) - 256 else Integer (B));
   function From_Limit (L : Alarm_Limit) return Byte is
     (if L < 0 then Byte (L + 256) else Byte (L));

   --  The scratchpad (Figure 9): temperature LSB, MSB, TH, TL,
   --  configuration, three reserved bytes, CRC
   subtype Scratchpad is Byte_Array (1 .. 9);

   --  Good: its CRC matches, and it isn't all zeros (a line held low
   --  reads as zeros, whose CRC is also zero)
   function Good (Pad : Scratchpad) return Boolean is
     (not All_Zero (Pad) and then CRC8 (Pad (1 .. 8)) = Pad (9));

   function Temperature_Of (Pad : Scratchpad) return Raw_16 is
     (Masked (To_Raw_16 (Pad (1), Pad (2)), Resolution_Of (Pad (5))));
   function High_Limit_Of (Pad : Scratchpad) return Alarm_Limit is
     (To_Limit (Pad (3)));
   function Low_Limit_Of (Pad : Scratchpad) return Alarm_Limit is
     (To_Limit (Pad (4)));
   function Resolution_Of (Pad : Scratchpad) return Resolution is
     (Resolution_Of (Pad (5)));

   --  The three bytes Write Scratchpad sends: TH, TL, configuration
   function Settings_Bytes
     (High, Low : Alarm_Limit; R : Resolution) return Byte_Array
   is ([From_Limit (High), From_Limit (Low), Config_Byte (R)])
     with Post => Settings_Bytes'Result'Length = 3;
end Keel.Device.DS18B20;
