--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.ST7789 (experimental): the Sitronix ST7789 TFT
--  controller, as on Adafruit's 1.3-inch 240 x 240 display, the
--  parts that need no bus. nanoFramework has no ST7789 binding; the
--  shape follows its other display bindings. Keel.Drivers.ST7789
--  drives the panel; these are its sizes and types, restated so a
--  program need not instantiate it.
with Interfaces;

package Keel.Device.ST7789
  with Pure, SPARK_Mode
is
   Width  : constant := 240;
   Height : constant := 240;

   --  RGB565, sent most significant byte first
   subtype Pixel is Interfaces.Unsigned_16;

   --  Quarter turns clockwise
   type Rotation is range 0 .. 3;

   --  A rectangle of the screen, in the rotated coordinates
   subtype Column is Natural range 0 .. Width - 1;
   subtype Row is Natural range 0 .. Height - 1;
   type Window is record
      X      : Column := 0;
      Y      : Row := 0;
      Across : Positive range 1 .. Width := Width;
      Down   : Positive range 1 .. Height := Height;
   end record
     with Predicate => X + Across <= Width and then Y + Down <= Height;

   Full_Screen : constant Window := (others => <>);

   function Pixels (W : Window) return Positive is (W.Across * W.Down)
     with Post => Pixels'Result <= Width * Height;

   --  RGB565 from 8-bit channels
   function RGB (Red, Green, Blue : Natural) return Pixel is
     (Pixel ((Red / 8) * 2**11 + (Green / 4) * 2**5 + Blue / 8))
     with Pre => Red <= 255 and then Green <= 255 and then Blue <= 255;

   Black : constant Pixel := 16#0000#;
   White : constant Pixel := 16#FFFF#;
   Red   : constant Pixel := 16#F800#;
   Green : constant Pixel := 16#07E0#;
   Blue  : constant Pixel := 16#001F#;
end Keel.Device.ST7789;
