--  SPDX-License-Identifier: Apache-2.0
--  The date and time, if the board keeps them: the RP2350's
--  always-on timer, set from the shell. It stops when the power
--  goes, so after a power pull the logger names files by boot.
with Interfaces;
with Keel;
with Keel.RTC;

package Wall_Clock is
   function Is_Set return Boolean;
   function Now return Keel.RTC.Date_Time
     with Pre => Is_Set;
   procedure Set (T : Keel.RTC.Date_Time; Stat : out Keel.Status)
     with Pre => Keel.RTC.Valid (T);
   --  Now for a FAT directory entry, 1980-01-01 if not set
   function Stamp return Interfaces.Unsigned_32;
end Wall_Clock;
