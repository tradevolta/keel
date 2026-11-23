--  SPDX-License-Identifier: Apache-2.0
--  Hand-written (not generated): both I2C controllers as one
--  register type. The generated code has I2C0 and I2C1 with the same
--  layout under two sets of type names (datasheet 12.2.17). Here
--  I2C1 is I2C0's record at I2C1's base, so one driver serves both
--  through Blocks.
with RP2350_SVD.I2C0; use RP2350_SVD.I2C0;

package RP2350_SVD.I2C_Blocks
  with Preelaborate
is
   type Port is range 0 .. 1;

   I2C1_Periph : aliased I2C0_Peripheral
     with Import, Address => I2C1_Base;

   type Block_Access is access all I2C0_Peripheral;

   function Blocks (P : Port) return Block_Access is
     (if P = 0 then I2C0_Periph'Access else I2C1_Periph'Access);
end RP2350_SVD.I2C_Blocks;
