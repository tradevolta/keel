--  SPDX-License-Identifier: Apache-2.0
--  I2C0 on GP4 (pin 6, SDA) and GP5 (pin 7, SCL), Chapter 14's pins
--  in Volume 1. The first breakout in the chain takes the header
--  pins; the rest hang off it on STEMMA QT cables, each breakout
--  bringing its own pull-ups.
with Keel.Bus.I2C.RP2350;  use Keel.Bus.I2C.RP2350;
with Commands;             use Commands;
with Keel.Clock.RP2350;

package body Sensor_Bus is
   Bus : Controller (I2C0);

   procedure Open (Result : out Keel.Status) is
   begin
      Keel.Bus.I2C.RP2350.Open
        (Bus, SDA => 4, SCL => 5, Rate => Rate, Result => Result);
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
      Keel.Bus.I2C.RP2350.Write (Sensor_Bus.Bus, To, Data, Stat);
   end Write;

   procedure Read
     (Bus  : in out Handle;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status)
   is
      pragma Unreferenced (Bus);
   begin
      Keel.Bus.I2C.RP2350.Read (Sensor_Bus.Bus, From, Data, Stat);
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
      Keel.Bus.I2C.RP2350.Write_Read
        (Sensor_Bus.Bus, To, Command, Data, Stat);
   end Write_Read;

   procedure Recover
     (Result : out Clear_Result; Clocks : out Natural) is
   begin
      Keel.Bus.I2C.RP2350.Recover (Bus, Result, Clocks);
   end Recover;

   procedure Abandon
     (From : Device_Address; Bits : Natural; Result : out Keel.Status)
   is
   begin
      if Bits > 7 then
         Result := Keel.Not_Supported;
         return;
      end if;
      Keel.Bus.I2C.RP2350.Abandon (Bus, From, Bits);
      Result := Keel.Ok;
   end Abandon;

   function Name return String is
     ("I2C0 on GP4/GP5, " & Image (Rate / 1_000) & " kHz");

   function Timing return String is
      T     : constant DW_Timing := Timing_Of (Bus);
      Clock : constant Natural :=
        Natural (Keel.Clock.RP2350.Sys_Frequency);
      Low   : constant Positive := DW_Low (T);
      High  : constant Positive := DW_High (T);
   begin
      return T.Mode'Image & " LCNT " & Image (T.LCNT) & " HCNT "
        & Image (T.HCNT) & " SPKLEN " & Image (T.SPKLEN) & " hold "
        & Image (T.Hold) & ": " & Image (Low) & "+" & Image (High)
        & " cycles, " & Image (Clock / (Low + High)) & " Hz";
   end Timing;

   function Counts return String is
      C : constant Keel.Bus.I2C.RP2350.Counts := Statistics (Bus);
   begin
      return "transfers " & Image (C.Transfers) & ", aborts "
        & Image (C.Aborts) & ", timeouts " & Image (C.Timeouts)
        & ", recoveries " & Image (C.Recovers) & ", interrupts "
        & Image (C.Handler_Runs);
   end Counts;
end Sensor_Bus;
