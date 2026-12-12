--  SPDX-License-Identifier: Apache-2.0
--  Reset the whole chip at once, from a fault handler: on the
--  STM32G4, AIRCR's SYSRESETREQ is a system reset (RM0440 Rev 9,
--  "Software reset"). Writing VECTKEY 0x05FA with SYSRESETREQ, bit
--  2, starts it.
package Chip_Reset is
   procedure Now
     with No_Return;
end Chip_Reset;
