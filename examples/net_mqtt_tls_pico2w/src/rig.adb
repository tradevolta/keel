--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with RP2350_SVD.ROSC;

package body Rig is
   procedure Entropy
     (Data : out Keel.Net.Byte_Array; Stat : out Keel.Net.Net_Status)
   is
   begin
      for I in Data'Range loop
         declare
            B : Keel.Net.Byte := 0;
         begin
            for Bit in 0 .. 7 loop
               B := B * 2
                 + (if RP2350_SVD.ROSC.ROSC_Periph.RANDOMBIT.RANDOMBIT
                    then 1 else 0);
            end loop;
            Data (I) := B;
         end;
      end loop;
      Stat := Keel.Net.Ok;
   end Entropy;
end Rig;
