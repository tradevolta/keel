--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.SHT4x: Sensirion's SHT40/41/45 humidity and
--  temperature sensors (datasheet version 7.3, June 2026). A
--  measurement is a one-byte command, a wait of up to 8.3 ms, and a
--  read of six bytes: temperature, its CRC, humidity, its CRC. The
--  sensor doesn't stretch the clock; while it measures it refuses
--  its address for a read (4.1). So the driver splits a measurement
--  in two, and the caller does the waiting.
with Interfaces;
with Keel.Bus.I2C; use Keel.Bus.I2C;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Drivers.SHT4x
  with SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_32;

   --  'Old under "and then" and "if" is evaluated on entry anyway
   pragma Unevaluated_Use_Of_Old (Allow);

   --  SHT40-AD1B and SHT41 and SHT45 (datasheet, page 1)
   Default_Address : constant Device_Address := 16#44#;

   --  Commands (4.5, Table 8)
   Measure_High : constant Byte := 16#FD#;
   Read_Serial  : constant Byte := 16#89#;
   Soft_Reset   : constant Byte := 16#94#;

   --  The longest high-repeatability measurement, and the longest
   --  soft reset, in microseconds (3.1, Table 5)
   Measure_Time : constant := 8_300;
   Reset_Time   : constant := 1_000;

   --  CRC-8 as Sensirion defines it (4.4, Table 7): polynomial 0x31,
   --  initial value 0xFF, no reflection, no final XOR. The definition,
   --  one bit at a time:
   function Step (CRC : Byte) return Byte is
     (if CRC >= 16#80# then (CRC * 2) xor 16#31# else CRC * 2);
   function Bits (CRC : Byte; N : Natural) return Byte is
     (if N = 0 then CRC else Bits (Step (CRC), N - 1))
     with Pre => N <= 8, Subprogram_Variant => (Decreases => N);
   function Spec_CRC (Hi, Lo : Byte) return Byte is
     (Bits (Bits (16#FF# xor Hi, 8) xor Lo, 8));

   --  The same CRC as the driver computes it, eight steps in a loop
   function Eight_Steps (C : Byte) return Byte
     with Post => Eight_Steps'Result = Bits (C, 8);
   function CRC8 (Hi, Lo : Byte) return Byte is
     (Eight_Steps (Eight_Steps (16#FF# xor Hi) xor Lo))
     with Post => CRC8'Result = Spec_CRC (Hi, Lo);

   --  Conversions (4.6), in hundredths: temperature in degrees C from
   --  -45.00 to 130.00, humidity in percent cropped to 0 .. 100.00
   --  as the datasheet advises
   subtype Ticks is Natural range 0 .. 65_535;
   subtype Centi_Celsius is Integer range -4_500 .. 13_000;
   subtype Centi_Percent is Natural range 0 .. 10_000;

   function Temperature (S : Ticks) return Centi_Celsius is
     (-4_500 + (17_500 * S + 32_767) / 65_535);
   function Humidity (S : Ticks) return Centi_Percent is
     (Integer'Max (0, Integer'Min (10_000,
        -600 + (12_500 * S + 32_767) / 65_535)));

   type Device is limited private;

   --  The bus status behind the last Bus_Error or No_Device
   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status
     with Global => null;

   --  Send the measure command. The result is ready Measure_Time
   --  later; until Collect reads it, the device is Measuring.
   --  Dev is in out: it is a limited private object that lives
   --  across calls. Start sets every field, so GNATprove notes
   --  that it reads none.
   pragma Warnings
     (GNATprove, Off, "unused initial value of ""Dev""");
   procedure Start
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
     with Global => null,
          Post   => Measuring (Dev) = (Stat = Ok);
   pragma Warnings
     (GNATprove, On, "unused initial value of ""Dev""");

   function Measuring (Dev : Device) return Boolean
     with Global => null;

   --  Read what Start measured. Not_Ready: Start wasn't called, or
   --  the sensor is still measuring and refused the read. Bad_CRC:
   --  either word failed its checksum; T and RH are then 0. Ok
   --  ends the measurement: the device is no longer Measuring.
   procedure Collect
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      T    : out Centi_Celsius;
      RH   : out Centi_Percent;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
     with Global => null,
          Post   =>
            (if Stat /= Ok then T = 0 and then RH = 0)
            and then (if Stat = Ok then not Measuring (Dev))
            and then (if not Measuring (Dev)'Old
                      then Stat = Not_Ready);

   --  The sensor's 32-bit serial number, two CRC-checked words. Not
   --  while it measures: Not_Ready. It leaves a measurement as it
   --  found it.
   procedure Serial_Number
     (Dev    : in out Device;
      Port   : in out Bus.Controller;
      Serial : out Interfaces.Unsigned_32;
      Stat   : out Reading_Status;
      Addr   : Device_Address := Default_Address)
     with Global => null,
          Post   =>
            Measuring (Dev) = Measuring (Dev)'Old
            and then (if Stat /= Ok then Serial = 0);
private
   type Device is limited record
      Last  : Keel.Bus.I2C.Status := Ok;
      Busy  : Boolean := False;
   end record;

   function Measuring (Dev : Device) return Boolean is (Dev.Busy);

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status
   is (Dev.Last);
end Keel.Drivers.SHT4x;
