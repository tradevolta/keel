--  SPDX-License-Identifier: Apache-2.0
with Keel.PIO;

package body Rig is
   procedure Put
     (S : in out Pixels.Strip; Pixel : Keel.Drivers.WS2812.Pixel_Bits;
      Stat : out Keel.Status) is
   begin
      Pixels.Put (S, Keel.PIO.Word (Pixel), Stat);
   end Put;

   procedure Latch (S : in out Pixels.Strip; Stat : out Keel.Status) is
   begin
      Pixels.Latch (S, Keel.Drivers.WS2812.Reset_Time, Stat);
   end Latch;
end Rig;
