--  SPDX-License-Identifier: Apache-2.0
--  A host WS2812 transport: it records the pixels it is sent and
--  counts latches, so the chain's wire order can be checked.
with Keel;
with Keel.Drivers.WS2812;

package Fake_Strip
  with SPARK_Mode => Off
is
   type Bits_Array is array (1 .. 16) of Keel.Drivers.WS2812.Pixel_Bits;

   type Strip is limited record
      Sent : Bits_Array := [others => 0];
      Count : Natural := 0;     --  pixels since the last latch
      Latches : Natural := 0;
      Fail : Boolean := False;
   end record;

   procedure Put
     (S : in out Strip; Pixel : Keel.Drivers.WS2812.Pixel_Bits;
      Stat : out Keel.Status);
   procedure Latch (S : in out Strip; Stat : out Keel.Status);
end Fake_Strip;
