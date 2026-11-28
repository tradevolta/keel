--  SPDX-License-Identifier: Apache-2.0
package body Keel.Audio.CIC
  with SPARK_Mode
is
   procedure Reset (F : out Filter) is
   begin
      F := (Integrators => [others => 0], Delays => [others => 0]);
   end Reset;

   procedure Decimate
     (F : in out Filter; First, Second : Bits_32; Y : out Sample)
   is
      I1 : Register := F.Integrators (1);
      I2 : Register := F.Integrators (2);
      I3 : Register := F.Integrators (3);
      I4 : Register := F.Integrators (4);
      X, Before : Register;

      --  The four integrators, once for each bit, top bit first
      procedure Integrate (Bits : Bits_32) is
      begin
         for N in reverse 0 .. 31 loop
            if (Bits / 2**N) mod 2 = 1 then
               I1 := I1 + 1;
            end if;
            I2 := I2 + I1;
            I3 := I3 + I2;
            I4 := I4 + I3;
         end loop;
      end Integrate;
   begin
      Integrate (First);
      Integrate (Second);
      F.Integrators := [I1, I2, I3, I4];

      --  The four combs, once for the sample
      X := I4;
      for S in 1 .. Stages loop
         Before := F.Delays (S);
         F.Delays (S) := X;
         X := X - Before;
      end loop;

      --  0 .. 2**24 around the middle; all 1s is one past the top
      Y := (if X >= 2**24 then Sample'Last
            else Sample (Integer (X) - 2**23));
   end Decimate;
end Keel.Audio.CIC;
