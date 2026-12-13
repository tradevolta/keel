--  SPDX-License-Identifier: Apache-2.0
package body Fake_Strip
  with SPARK_Mode => Off
is
   procedure Put
     (S : in out Strip; Pixel : Keel.Drivers.WS2812.Pixel_Bits;
      Stat : out Keel.Status) is
   begin
      if S.Fail then
         Stat := Keel.Timeout;
         return;
      end if;
      if S.Count < S.Sent'Last then
         S.Count := S.Count + 1;
         S.Sent (S.Count) := Pixel;
      end if;
      Stat := Keel.Ok;
   end Put;

   procedure Latch (S : in out Strip; Stat : out Keel.Status) is
   begin
      S.Latches := S.Latches + 1;
      S.Count := 0;
      Stat := Keel.Ok;
   end Latch;
end Fake_Strip;
