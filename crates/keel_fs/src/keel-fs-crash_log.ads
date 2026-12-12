--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.Crash_Log: crash dumps kept in a flash region, one 64-byte
--  slot each, in the order they were saved. Save only programs a
--  free slot and never erases, so a fault handler can call it: the
--  region must have been prepared while the program ran normally.
--  Clear erases the region; a full log refuses Save with Full.
with Interfaces; use Interfaces;
with Keel.Faults;
with Keel.FS.Crash;

generic
   with package Flash is new Keel.Flash.Region_Signature (<>);
package Keel.FS.Crash_Log
  with SPARK_Mode
is
   --  Sectors hold whole slots, and the region at most 1 024 of them
   function Geometry_OK return Boolean is
     (Flash.Sector_Size mod Crash.Slot_Size = 0
      and then Flash.Sectors <= 64
      and then Flash.Sector_Size <= 16_384
      and then Flash.Sectors * (Flash.Sector_Size / Crash.Slot_Size)
                 in 1 .. 1_024);

   Max_Slots : constant := 1_024;
   subtype Slot_Count is Natural range 0 .. Max_Slots;

   function Slots return Slot_Count
     with Pre => Geometry_OK;

   --  Dumps in the log: the slots before the first free one
   function Count return Slot_Count
     with Pre => Geometry_OK;

   --  Dump N, the oldest first; Valid False if its CRC is wrong
   procedure Get
     (N : Positive; D : out Keel.Faults.Dump;
      Sequence : out Unsigned_32; Valid : out Boolean)
     with Pre => Geometry_OK and then N <= Slots;

   --  Program D into the first free slot: Full if there is none,
   --  Device_Error if the flash refused
   procedure Save (D : Keel.Faults.Dump; R : out Result)
     with Pre => Geometry_OK;

   --  Erase the whole region
   procedure Clear (R : out Result)
     with Pre => Geometry_OK;
end Keel.FS.Crash_Log;
