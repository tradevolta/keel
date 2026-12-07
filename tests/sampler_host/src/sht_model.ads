--  SPDX-License-Identifier: Apache-2.0
--  A model of the SHT40 for Keel.Bus.I2C.Fake, from the datasheet:
--  a measurement takes Measure_Ms, and the device doesn't
--  acknowledge a read before then. Its CRC is computed here, bit by
--  bit, independently of the driver's.
with Keel.Bus.I2C; use Keel.Bus.I2C;

package SHT_Model is
   Address    : constant Device_Address := 16#44#;
   --  Raw words the next measurement returns
   T_Raw      : Natural := 16#6666#;
   RH_Raw     : Natural := 16#8000#;
   --  Milliseconds a measurement takes (8.3 on the part)
   Measure_Ms : Natural := 8;
   --  Spoil the checksum of this many measurements
   Spoil      : Natural := 0;
   Measures   : Natural := 0;

   procedure Attach;
   procedure Detach;
end SHT_Model;
