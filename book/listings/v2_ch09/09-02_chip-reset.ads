--  SPDX-License-Identifier: Apache-2.0
--  Reset the whole chip at once, from a fault handler: no waiting
--  for the console, no interrupt. On the RP2350 that is the
--  watchdog's trigger. AIRCR's SYSRESETREQ would reset only the core
--  that sets it, not the peripherals (RP2350 datasheet, M33 AIRCR).
with Keel.Watchdog.RP2350;

package Chip_Reset is
   procedure Now renames Keel.Watchdog.RP2350.Force;
end Chip_Reset;
