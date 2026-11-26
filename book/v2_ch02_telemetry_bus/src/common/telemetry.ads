--  SPDX-License-Identifier: Apache-2.0
--  The telemetry bus's two frames. Every node has a number, 1 to 15,
--  and sends both with standard identifiers and eight data bytes:
--  sensors at 100h + node every two seconds, a heartbeat at 700h +
--  node every second. A lower identifier wins arbitration, so any
--  sensor frame goes before any heartbeat. Numbers in the data are
--  little-endian; a sensor the node lacks is sent as Absent.
with Keel.Bus.CAN;  use Keel.Bus.CAN;

package Telemetry is
   subtype Node_Number is Standard_Id range 1 .. 15;

   Sensor_Base    : constant Standard_Id := 16#100#;
   Heartbeat_Base : constant Standard_Id := 16#700#;

   --  Where the temperature came from
   type Source is (None, BME280, SHT40);

   --  Bytes 0-1 hundredths of a degree, 2-3 hundredths of a percent
   --  of relative humidity, 4-6 pascals, 7 the source in the high
   --  four bits and a sequence number, 0 to 15, in the low four
   No_Temperature : constant := -32_768;
   No_Humidity    : constant := 16#FFFF#;
   No_Pressure    : constant := 16#FF_FFFF#;

   type Sensors is record
      Centi_C  : Integer range -32_768 .. 32_767 := No_Temperature;
      Centi_RH : Natural range 0 .. 16#FFFF#     := No_Humidity;
      Pascals  : Natural range 0 .. 16#FF_FFFF#  := No_Pressure;
      From     : Source                          := None;
      Sequence : Natural range 0 .. 15           := 0;
   end record;

   --  Byte 0 the error state (0 active, 1 passive, 2 bus off), 1
   --  TEC, 2 REC, 3-6 milliseconds since the node started, 7 a
   --  sequence number, 0 to 255
   type Heartbeat is record
      State     : Error_State          := Error_Active;
      TEC, REC  : Count_8              := 0;
      Uptime_Ms : Natural              := 0;
      Sequence  : Natural range 0 .. 255 := 0;
   end record;

   function Sensor_Frame (From : Node_Number; S : Sensors) return Frame;
   function Heartbeat_Frame
     (From : Node_Number; H : Heartbeat) return Frame;

   type Kind is (Sensor_Kind, Heartbeat_Kind, Other_Kind);

   --  A data frame with a standard identifier, eight bytes, and an
   --  identifier in one of the two ranges; anything else is Other
   function Kind_Of (F : Frame) return Kind;

   function Node_Of (F : Frame) return Node_Number
     with Pre => Kind_Of (F) /= Other_Kind;
   function To_Sensors (F : Frame) return Sensors
     with Pre => Kind_Of (F) = Sensor_Kind;
   function To_Heartbeat (F : Frame) return Heartbeat
     with Pre => Kind_Of (F) = Heartbeat_Kind;
end Telemetry;
