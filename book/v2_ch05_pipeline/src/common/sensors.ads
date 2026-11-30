--  SPDX-License-Identifier: Apache-2.0
--  The pipeline's sensors, as the sampler sees them: one call
--  reads both, and may wait for the conversion. Each board's body
--  is its own: the BME280 and the SHT40 on the Pico, a synthetic
--  source on the NUCLEO.
package Sensors is
   type Sample is record
      Seq      : Natural := 0;
      At_Ms    : Natural := 0;
      Centi_C  : Integer := 0;     --  the BME280, hundredths
      Centi_RH : Natural := 0;
      Pascals  : Natural := 0;
      SHT_C    : Integer := 0;     --  the SHT40
      SHT_RH   : Natural := 0;
      Good     : Boolean := False;
   end record;

   --  Set the bus and the devices up; Found is how many answered
   procedure Open (Found : out Natural);

   --  Start both conversions, wait for them, collect. Good says
   --  both gave a value. A bus that is stuck is cleared here.
   procedure Read (S : in out Sample);

   function Name return String;
   function Recoveries return Natural;
end Sensors;
