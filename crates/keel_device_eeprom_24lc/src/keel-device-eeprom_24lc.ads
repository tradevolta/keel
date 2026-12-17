--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.EEPROM_24LC (experimental): Microchip's 24LC family
--  of I2C EEPROMs with a two-byte address, after nanoFramework's
--  Iot.Device.At24cxx: the address and each part's size and page.
--  The paging and the write-cycle polling are
--  Keel.Drivers.EEPROM_24LC's (proved: a write never crosses a page).
--  Sizes and pages from Microchip's datasheets: 24LC32A (DS20001713),
--  24LC64, 24LC128, 24LC256 and 24LC512.
package Keel.Device.EEPROM_24LC
  with Pure, SPARK_Mode
is
   --  A2, A1, A0 to GND is 0x50; the straps give 0x50 .. 0x57
   Default_I2C_Address : constant := 16#50#;

   type Part is record
      Size : Positive;  --  bytes
      Page : Positive;  --  bytes a write may hold
   end record;

   Part_24LC32A : constant Part := (Size => 4_096, Page => 32);
   Part_24LC64 : constant Part := (Size => 8_192, Page => 32);
   Part_24LC128 : constant Part := (Size => 16_384, Page => 64);
   Part_24LC256 : constant Part := (Size => 32_768, Page => 64);
   Part_24LC512 : constant Part := (Size => 65_536, Page => 128);

   --  The longest write cycle, in microseconds
   Write_Cycle_Time : constant := 5_000;

   --  Whether Length bytes from Address lie in a part of Size bytes
   function In_Range (Size, Address, Length : Natural) return Boolean is
     (Length >= 1 and then Length <= Size
      and then Address <= Size - Length);
end Keel.Device.EEPROM_24LC;
