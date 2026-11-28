--  SPDX-License-Identifier: Apache-2.0
--  Keel.Audio.CIC: PDM bits to PCM samples. Hogenauer's cascaded
--  integrator-comb filter with N = 4 stages, a ratio R = 64 and a
--  differential delay M = 1: four integrators run at the bit rate,
--  and four combs at a 64th of it. Its gain is R**N = 2**24, so 64
--  bits in which every bit is 1 give 2**24, and a stream of half 1s
--  gives 2**23, which Decimate takes away. A DC input grows the
--  integrators without bound; they wrap mod 2**32, and the output is
--  still exact, because the true output fits in 32 bits.
package Keel.Audio.CIC
  with Pure, SPARK_Mode
is
   Stages : constant := 4;
   Ratio  : constant := PDM_Ratio;

   type Filter is private;

   --  Start again: the first four samples after it are the filter
   --  filling, not sound
   procedure Reset (F : out Filter);

   --  Run 64 bits through F, from the top bit of First to the bottom
   --  bit of Second, and give the sample they end on
   procedure Decimate
     (F : in out Filter; First, Second : Bits_32; Y : out Sample);
private
   type Register is mod 2**32;
   type Registers is array (1 .. Stages) of Register;

   type Filter is record
      Integrators : Registers := [others => 0];
      --  Each comb's input one sample ago
      Delays      : Registers := [others => 0];
   end record;
end Keel.Audio.CIC;
