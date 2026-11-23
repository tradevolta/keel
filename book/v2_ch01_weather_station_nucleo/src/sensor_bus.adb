--  SPDX-License-Identifier: Apache-2.0
--  I2C1 on the NUCLEO-G474RE's Arduino header: SDA on D14 (PB9),
--  SCL on D15 (PB8), power from CN6 pin 4 (3V3) and pin 6 (GND)
--  (UM2505, Table 15). The driver is polled and keeps no counts, so this body
--  counts the transfers and the failures itself.
with Commands;               use Commands;
with Keel.Bus.I2C.STM32G4;   use Keel.Bus.I2C.STM32G4;
with Keel.Clock.STM32G4;

package body Sensor_Bus is
   Bus : Controller (I2C1);

   Transfers, Failures, Clears : Natural := 0;

   procedure Count (Stat : Status) is
   begin
      Transfers := Transfers + 1;
      if Stat /= Ok then
         Failures := Failures + 1;
      end if;
   end Count;

   procedure Open (Result : out Keel.Status) is
   begin
      Keel.Bus.I2C.STM32G4.Open (Bus, Rate, Result);
   end Open;

   function Is_Open return Boolean is (Is_Open (Bus));

   procedure Write
     (Bus  : in out Handle;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status)
   is
      pragma Unreferenced (Bus);
   begin
      Keel.Bus.I2C.STM32G4.Write (Sensor_Bus.Bus, To, Data, Stat);
      Count (Stat);
   end Write;

   procedure Read
     (Bus  : in out Handle;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status)
   is
      pragma Unreferenced (Bus);
   begin
      Keel.Bus.I2C.STM32G4.Read (Sensor_Bus.Bus, From, Data, Stat);
      Count (Stat);
   end Read;

   procedure Write_Read
     (Bus     : in out Handle;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status)
   is
      pragma Unreferenced (Bus);
   begin
      Keel.Bus.I2C.STM32G4.Write_Read
        (Sensor_Bus.Bus, To, Command, Data, Stat);
      Count (Stat);
   end Write_Read;

   procedure Recover (Result : out Clear_Result; Clocks : out Natural) is
   begin
      Keel.Bus.I2C.STM32G4.Recover (Bus, Result, Clocks);
      Clears := Clears + 1;
   end Recover;

   --  The STM32G4 driver has no hand-made read to leave unfinished
   procedure Abandon
     (From : Device_Address; Bits : Natural; Result : out Keel.Status)
   is
      pragma Unreferenced (From, Bits);
   begin
      Result := Keel.Not_Supported;
   end Abandon;

   function Name return String is
     ("I2C1 on PB9/PB8 (D14/D15), " & Image (Rate / 1_000) & " kHz");

   function Timing return String is
      T     : constant ST_Timing := Timing_Of (Bus);
      Clock : constant Natural :=
        Natural (Keel.Clock.STM32G4.Sys_Frequency);
   begin
      return "PRESC " & Image (T.PRESC) & " SCLDEL " & Image (T.SCLDEL)
        & " SDADEL " & Image (T.SDADEL) & " SCLH " & Image (T.SCLH)
        & " SCLL " & Image (T.SCLL) & " at " & Image (Clock) & " Hz";
   end Timing;

   function Counts return String is
     ("transfers " & Image (Transfers) & ", failures "
      & Image (Failures) & ", recoveries " & Image (Clears));
end Sensor_Bus;
