--  SPDX-License-Identifier: Apache-2.0
--  The always-on timer, Volume 1's Chapter 14 clock
with Keel.FS.Dates;
with Keel.RTC.RP2350;

package body Wall_Clock is
   function Is_Set return Boolean is (Keel.RTC.RP2350.Running);

   function Now return Keel.RTC.Date_Time is
     (Keel.RTC.Split (Keel.RTC.RP2350.Now));

   procedure Set (T : Keel.RTC.Date_Time; Stat : out Keel.Status) is
   begin
      if Is_Set then
         Keel.RTC.RP2350.Set (Keel.RTC.Join (T));
      else
         Keel.RTC.RP2350.Start (Keel.RTC.Join (T));
      end if;
      Stat := Keel.Ok;
   end Set;

   function Stamp return Interfaces.Unsigned_32 is
     (Keel.FS.Dates.Pack
        (if Is_Set then Now else (others => <>)));
end Wall_Clock;
