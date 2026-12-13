--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.WS2812 (experimental): the image of a WS2812 (NeoPixel)
--  chain, after nanoFramework's Iot.Device.Ws28xx (its Image, a
--  BitmapImage one pixel high, with SetPixel and Clear). The colour
--  type, the green-red-blue order and the dimming are
--  Keel.Drivers.WS2812's. Here: a static buffer, one colour a
--  pixel, a brightness, and the bytes in the order they cross the
--  wire, all proved with SPARK. No heap: the size is a discriminant.
--
--  The wire (Worldsemi WS2812B-V5/W datasheet, V6.1): each LED takes
--  the first 24 bits that reach it, G7 .. G0, R7 .. R0, B7 .. B0, and
--  passes the rest on; a low line for more than 280 us latches the
--  chain. The bit timing is the transport's (Keel.PIO.RP2350.WS2812
--  on the RP2350).
with Keel.Drivers.WS2812;

package Keel.Device.WS2812
  with Pure, SPARK_Mode
is
   package Colours renames Keel.Drivers.WS2812;
   use type Colours.Colour;

   use type Colours.Intensity;
   use type Colours.Colour_Array;

   subtype Colour is Colours.Colour;
   subtype Intensity is Colours.Intensity;

   Max_Pixels : constant := 1_024;
   subtype Pixel_Count is Positive range 1 .. Max_Pixels;

   type Image (Count : Pixel_Count) is record
      Pixels : Colours.Colour_Array (1 .. Count) :=
        [others => Colours.Black];
      Brightness : Intensity := 255;
   end record;

   function Pixel_Of (I : Image; Index : Positive) return Colour is
     (I.Pixels (Index))
     with Pre => Index <= I.Count;

   --  SetPixel
   procedure Set_Pixel (I : in out Image; Index : Positive; C : Colour)
     with Pre => Index <= I.Count,
          Post => I.Pixels (Index) = C
                  and then I.Brightness = I.Brightness'Old
                  and then (for all J in 1 .. I.Count =>
                              (if J /= Index
                               then I.Pixels (J) = I.Pixels'Old (J)));

   --  Clear, and Clear (colour)
   procedure Clear (I : in out Image; C : Colour := Colours.Black)
     with Post => (for all J in 1 .. I.Count => I.Pixels (J) = C)
                  and then I.Brightness = I.Brightness'Old;

   procedure Set_Brightness (I : in out Image; Level : Intensity)
     with Post => I.Brightness = Level
                  and then I.Pixels = I.Pixels'Old;

   --  The 24 bits pixel Index sends, dimmed
   function Wire_Bits (I : Image; Index : Positive)
     return Colours.Pixel_Bits
   is (Colours.GRB (Colours.Dimmed (I.Pixels (Index), I.Brightness)))
     with Pre => Index <= I.Count;

   --  The chain's bytes in wire order: three a pixel, green, red,
   --  blue, each dimmed. For a transport that takes bytes (SPI, DMA).
   type Byte_Array is array (Positive range <>) of Intensity;

   procedure Encode (I : Image; Data : out Byte_Array)
     with Pre => Data'First = 1 and then Data'Length = 3 * I.Count,
          Post =>
            (for all P in 1 .. I.Count =>
               Data (3 * P - 2)
                 = Colours.Dimmed (I.Pixels (P), I.Brightness).Green
               and then Data (3 * P - 1)
                 = Colours.Dimmed (I.Pixels (P), I.Brightness).Red
               and then Data (3 * P)
                 = Colours.Dimmed (I.Pixels (P), I.Brightness).Blue);

   --  Bit timing from the datasheet, in nanoseconds, for a
   --  transport's own check: T0H 220 .. 380, T1H 580 .. 1000, T0L
   --  and T1L 580 .. 1000 (V6.1 table "Data transfer time"); latch
   --  low time above 280 us.
   T0H_Min : constant := 220;
   T0H_Max : constant := 380;
   T1H_Min : constant := 580;
   T1H_Max : constant := 1_000;
   Latch_Min_Us : constant := 280;
end Keel.Device.WS2812;
