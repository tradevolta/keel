--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers: one child package per device. A driver is a generic
--  over the signature of the bus it needs (Keel.OneWire's, and from
--  Chapter 15 the serial buses'), so it never names a chip.
package Keel.Drivers
  with Pure, SPARK_Mode
is
   --  What a sensor driver's operation comes back with, from Chapter
   --  17's I2C drivers on.
   --  No_Device: nothing acknowledged the device's address.
   --  Not_Ready: the device is there but refused to be read yet, as
   --  an SHT4x does while it measures.
   --  Bus_Error: the bus failed some other way; the driver's
   --  Last_Bus_Status says how.
   --  Wrong_Chip: the identity register held another chip's value.
   --  Bad_CRC: the data failed its checksum.
   --  Out_Of_Range: a value the driver's arithmetic refuses rather
   --  than overflow on.
   type Reading_Status is
     (Ok, No_Device, Not_Ready, Bus_Error, Wrong_Chip, Bad_CRC,
      Out_Of_Range);
end Keel.Drivers;
