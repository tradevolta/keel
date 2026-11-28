--  SPDX-License-Identifier: Apache-2.0
package body Keel.Audio
  with SPARK_Mode
is
   --  A sample's 16 bits, two's complement
   function Raw (S : Sample_16) return Bits_32 is
     (if S < 0 then Bits_32 (Integer (S) + 2**16) else Bits_32 (S))
     with Post => Raw'Result < 2**16;

   function Pack (Left, Right : Sample_16) return Bits_32 is
     (Raw (Left) * 2**16 + Raw (Right));
end Keel.Audio;
