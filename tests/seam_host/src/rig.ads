--  SPDX-License-Identifier: Apache-2.0
--  The host test's tasks, protected objects and jobs. The Jorvik
--  profile wants them at library level, so they live here and
--  Seam_Host, the main program, drives them.
with Keel;
with Keel.Exec.Jorvik;
with Keel.Sync.Jorvik;
with Keel.Time;

package Rig is
   type Action is (Signal_Event, Do_Nothing);

   --  Two events, and a helper task that signals one after a delay
   Plain : Keel.Sync.Jorvik.Event;
   Timed : Keel.Sync.Jorvik.Event;

   procedure Signal_After (Target : Natural; Millis : Natural);

   --  Periodic jobs. Fast takes no time, Slow takes 50 ms.
   procedure Start_Jobs;
   function Fast_Stats return Keel.Exec.Jorvik.Statistics;
   function Slow_Stats return Keel.Exec.Jorvik.Statistics;
   --  The worst distance of a Fast release from its grid
   function Fast_Jitter return Keel.Time.Time_Span;
   function Slow_Jitter return Keel.Time.Time_Span;

   --  A writer and a reader of a double buffer; each element holds
   --  one number four times, and a torn read would differ
   procedure Start_Buffer;
   type Buffer_Report is record
      Torn      : Natural;
      Out_Of_Order : Natural;
      Seen      : Natural;
      Swapped   : Natural;
      Refused   : Natural;
   end record;
   function Buffer_Result return Buffer_Report;
   function Buffer_Rules_Hold return Boolean;

   --  Chapter 1's BME280 driver in a periodic task
   procedure Start_Sensor;
   type Sensor_Report is record
      Reads  : Natural;
      Good   : Natural;
      Centi_C : Integer;
      Pascals : Integer;
   end record;
   function Sensor_Result return Sensor_Report;
   --  The same driver, called from the caller's own task
   procedure Read_Directly (Centi_C, Pascals : out Integer);
end Rig;
