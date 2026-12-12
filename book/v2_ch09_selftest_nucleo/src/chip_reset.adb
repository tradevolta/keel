--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with System;

package body Chip_Reset is
   --  The Cortex-M4's Application Interrupt and Reset Control
   --  Register
   AIRCR : Unsigned_32
     with Import, Volatile,
          Address => System'To_Address (16#E000_ED0C#);

   procedure Now is
   begin
      AIRCR := 16#05FA_0004#;
      loop
         null;
      end loop;
   end Now;
end Chip_Reset;
