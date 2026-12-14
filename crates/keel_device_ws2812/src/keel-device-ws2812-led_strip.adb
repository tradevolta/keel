--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.WS2812.LED_Strip
  with SPARK_Mode => Off
is
   function Is_Open (T : Transport_Handle'Class) return Boolean is
     (T.Opened);

   function Count_Of (S : Strip) return Pixel_Count is (S.Count);
   function Pixel_Of (S : Strip; Index : Positive) return Colour is
     (Pixel_Of (S.Picture, Index));
   function Brightness_Of (S : Strip) return Intensity is
     (S.Picture.Brightness);

   procedure Set_Pixel (S : in out Strip; Index : Positive; C : Colour)
   is
   begin
      Set_Pixel (S.Picture, Index, C);
   end Set_Pixel;

   procedure Clear (S : in out Strip; C : Colour := Colours.Black) is
   begin
      Clear (S.Picture, C);
   end Clear;

   procedure Set_Brightness (S : in out Strip; Level : Intensity) is
   begin
      Set_Brightness (S.Picture, Level);
   end Set_Brightness;

   procedure Set_Image (S : in out Strip; I : Image) is
   begin
      S.Picture := I;
   end Set_Image;

   procedure Update (S : in out Strip; Stat : out Keel.Device.Status) is
   begin
      if not S.Port.Opened then
         Stat := Not_Open;
         return;
      end if;
      Stat := Ok;
      for P in 1 .. S.Count loop
         S.Port.Put (Wire_Bits (S.Picture, P), Stat);
         exit when Stat /= Ok;
      end loop;
      if Stat = Ok then
         S.Port.Latch (Stat);
      end if;
   end Update;
end Keel.Device.WS2812.LED_Strip;
