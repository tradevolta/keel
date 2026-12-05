--  SPDX-License-Identifier: Apache-2.0
--  Keel has no driver for the STM32G4's RTC yet: the clock is never
--  set, and files are named by boot
with Keel.FS.Dates;

package body Wall_Clock is
   function Is_Set return Boolean is (False);

   function Now return Keel.RTC.Date_Time is ((others => <>));

   procedure Set (T : Keel.RTC.Date_Time; Stat : out Keel.Status) is
      pragma Unreferenced (T);
   begin
      Stat := Keel.Not_Supported;
   end Set;

   function Stamp return Interfaces.Unsigned_32 is
     (Keel.FS.Dates.Pack ((others => <>)));
end Wall_Clock;
