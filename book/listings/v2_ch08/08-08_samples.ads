--  SPDX-License-Identifier: Apache-2.0
--  A reading of the SHT40 with the time it was taken, and the queue
--  that carries readings from the sampler to whoever prints them.
with Keel.Ring_Buffers;

package Samples
  with SPARK_Mode
is
   --  The SHT40's ranges, in hundredths (datasheet 4.6)
   subtype Centi_Celsius is Integer range -4_500 .. 13_000;
   subtype Centi_Percent is Natural range 0 .. 10_000;

   type Sample is record
      At_Ms : Natural;
      T     : Centi_Celsius;
      RH    : Centi_Percent;
   end record;

   None : constant Sample := (At_Ms => 0, T => 0, RH => 0);

   --  Sixteen slots: eight seconds of readings at one a second is
   --  half a ring, and the printer has time to spare
   package Rings is new Keel.Ring_Buffers
     (Element => Sample, Initial => None, Size_Bits => 4);
end Samples;
