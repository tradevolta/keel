--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.WS2812.LED_Strip (experimental): a WS2812 chain on a
--  transport handle, after nanoFramework's Ws28xx/Ws2812b: Image,
--  SetPixel, Clear and Update. Transport_Handle is what sends the
--  bits: Put queues one pixel's 24, Latch waits for the last and
--  holds the line low. The generic child Bus_Adapter makes one from
--  any Keel.Drivers.WS2812.Strip_Signature, such as the RP2350's PIO
--  transport Keel.PIO.RP2350.WS2812 (nanoFramework drives the chain
--  from SPI instead; Keel's PIO times each bit exactly).
package Keel.Device.WS2812.LED_Strip
  with SPARK_Mode => Off
is
   type Transport_Handle is abstract tagged limited private;

   procedure Put
     (T : in out Transport_Handle; Pixel : Colours.Pixel_Bits;
      Stat : out Keel.Device.Status) is abstract;
   procedure Latch
     (T : in out Transport_Handle; Stat : out Keel.Device.Status)
   is abstract;

   function Is_Open (T : Transport_Handle'Class) return Boolean;

   type Strip
     (Port : not null access Transport_Handle'Class;
      Count : Pixel_Count)
   is limited private;

   function Count_Of (S : Strip) return Pixel_Count;
   function Pixel_Of (S : Strip; Index : Positive) return Colour
     with Pre => Index <= Count_Of (S);
   function Brightness_Of (S : Strip) return Intensity;

   procedure Set_Pixel (S : in out Strip; Index : Positive; C : Colour)
     with Pre => Index <= Count_Of (S);
   procedure Clear (S : in out Strip; C : Colour := Colours.Black);
   procedure Set_Brightness (S : in out Strip; Level : Intensity);
   --  The image itself, for code that fills it with Keel.Device.WS2812
   procedure Set_Image (S : in out Strip; I : Image)
     with Pre => I.Count = Count_Of (S);

   --  Update: send the image and latch it. Not_Open: the transport
   --  isn't open. Io_Error: it failed (a PIO FIFO timeout).
   procedure Update (S : in out Strip; Stat : out Keel.Device.Status);

private
   type Transport_Handle is abstract tagged limited record
      Opened : Boolean := False;
   end record;

   type Strip
     (Port : not null access Transport_Handle'Class;
      Count : Pixel_Count)
   is limited record
      Picture : Image (Count);
   end record;
end Keel.Device.WS2812.LED_Strip;
