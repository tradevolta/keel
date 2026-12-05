--  SPDX-License-Identifier: Apache-2.0
--  Calibration offsets in the 24LC32 EEPROM, in two copies, each
--  with a sequence number and a CRC-32. Save writes over the older
--  copy, so a power cut in the middle leaves the newer one whole.
with Keel.Bus.I2C;

package Calibration is
   --  Added to the BME280's readings, in its own units: hundredths
   --  of a degree, pascals, hundredths of a percent
   type Offsets is record
      Centi_C : Integer := 0;
      Pascals : Integer := 0;
      Centi_RH : Integer := 0;
   end record;

   --  Read both copies and take the newer valid one; none valid
   --  means no offsets
   procedure Load (Stat : out Keel.Bus.I2C.Status);
   function Current return Offsets;

   procedure Save (O : Offsets; Stat : out Keel.Bus.I2C.Status);

   --  "copy A sequence 3 valid, copy B sequence 2 valid"
   function Copies return String;
end Calibration;
