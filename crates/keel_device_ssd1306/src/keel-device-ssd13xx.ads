--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Ssd13xx (experimental): the parts of Solomon
--  Systech's SSD13xx OLED controllers that need no bus, after
--  nanoFramework's Iot.Device.Ssd13xx: a 128 x 64 frame buffer in the
--  controller's own layout, drawing into it, and the start-up
--  sequence. From the SSD1306 datasheet, rev. 1.1 (April 2008), and
--  its charge pump application note, rev. 0.4. The display RAM is
--  eight pages of 128 bytes; bit n of a byte is row 8 * page + n
--  (10.1.3). Text uses Keel.UI.Fonts' 8 x 8 font, as nanoFramework's
--  BasicFont is 8 x 8. Proved with SPARK: drawing off the screen is
--  clipped, never an index out of range.
with Interfaces;

package Keel.Device.Ssd13xx
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   subtype Byte is Interfaces.Unsigned_8;
   type Byte_Array is array (Natural range <>) of Byte;

   --  SA0 low is 0x3C, high 0x3D (8.1.5)
   Default_I2c_Address : constant := 16#3C#;
   Secondary_I2c_Address : constant := 16#3D#;

   --  The control byte of an I2C transfer: commands or data (8.1.5)
   Command_Mode : constant Byte := 16#00#;
   Data_Mode : constant Byte := 16#40#;

   Width : constant := 128;
   Height : constant := 64;
   Pages : constant := Height / 8;
   Buffer_Size : constant := Width * Pages;

   subtype Column is Natural range 0 .. Width - 1;
   subtype Row is Natural range 0 .. Height - 1;
   subtype Page is Natural range 0 .. Pages - 1;
   subtype Buffer_Index is Natural range 0 .. Buffer_Size - 1;

   type Frame_Buffer is array (Buffer_Index) of Byte;

   --  Where pixel (X, Y) is, and its bit
   function Index (X : Column; Y : Row) return Buffer_Index is
     ((Y / 8) * Width + X);
   function Bit (Y : Row) return Byte is
     (Interfaces.Shift_Left (1, Y mod 8));

   --  Coordinates for drawing: anything off the screen is clipped
   subtype Coordinate is Integer range -32_768 .. 32_767;

   function Get_Pixel (F : Frame_Buffer; X : Column; Y : Row)
     return Boolean
   is ((F (Index (X, Y)) and Bit (Y)) /= 0);

   procedure Clear (F : out Frame_Buffer)
     with Post => (for all I in Buffer_Index => F (I) = 0);

   procedure Draw_Pixel
     (F : in out Frame_Buffer; X, Y : Coordinate; On : Boolean := True)
     with Post =>
       (if X in Column and then Y in Row
        then Get_Pixel (F, X, Y) = On);

   procedure Draw_Horizontal_Line
     (F : in out Frame_Buffer; X, Y : Coordinate; Length : Natural;
      On : Boolean := True);
   procedure Draw_Vertical_Line
     (F : in out Frame_Buffer; X, Y : Coordinate; Length : Natural;
      On : Boolean := True);

   --  One 8 x 8 glyph with its top left corner at (X, Y); a
   --  character the font lacks draws as '?'
   Char_Width : constant := 8;
   Char_Height : constant := 8;
   procedure Draw_Char
     (F : in out Frame_Buffer; X, Y : Coordinate; C : Character;
      On : Boolean := True);

   --  Text from (X, Y) to the right, one glyph every 8 columns
   procedure Draw_String
     (F : in out Frame_Buffer; X, Y : Coordinate; S : String;
      On : Boolean := True);

   --  The start-up sequence for a 128 x 64 module with the internal
   --  charge pump: the software flow of the charge pump note
   --  (Figure 2), with horizontal addressing; the same bytes
   --  Keel.Drivers.SSD1306 sends
   Init_Sequence : constant Byte_Array :=
     [16#AE#, --  display off
      16#D5#, 16#80#, --  clock divide ratio and oscillator
      16#A8#, 16#3F#, --  multiplex ratio: 64 rows
      16#D3#, 16#00#, --  display offset 0
      16#40#, --  start line 0
      16#8D#, 16#14#, --  charge pump on
      16#20#, 16#00#, --  horizontal addressing mode
      16#A1#, --  column 127 is SEG0
      16#C8#, --  scan COM63 to COM0
      16#DA#, 16#12#, --  alternative COM pins
      16#81#, 16#CF#, --  contrast
      16#D9#, 16#F1#, --  pre-charge period
      16#DB#, 16#40#, --  VCOMH deselect level
      16#A4#, --  show the RAM
      16#A6#, --  normal, not inverse
      16#AF#]; --  display on

   --  The window a full frame is written into: columns 0 .. 127,
   --  pages 0 .. 7 (10.1.4, 10.1.5)
   Window : constant Byte_Array :=
     [16#21#, 0, Width - 1, 16#22#, 0, Pages - 1];
end Keel.Device.Ssd13xx;
