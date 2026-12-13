--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.OLED.SSD1306 (experimental): a 128 x 64 SSD1306
--  OLED on any Keel.Device.I2C_Bus device, after nanoFramework's
--  Iot.Device.Ssd13xx.Ssd1306. The screen keeps its frame buffer in
--  its own record, 1 KiB with no heap: drawing changes the buffer,
--  and Flush sends it, as in nanoFramework.
with Keel.Device.I2C_Bus;

package Keel.Device.OLED.SSD1306
  with SPARK_Mode => Off
is
   type Screen
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Send the start-up sequence and clear the buffer; the panel
   --  shows its old RAM until the next Flush
   procedure Open (S : in out Screen; Stat : out Status);
   function Is_Open (S : Screen) return Boolean;

   --  SendCommand: Command after a command control byte, 1 to 254
   --  bytes
   procedure Write_Command
     (S : in out Screen; Command : Byte_Array; Stat : out Status);

   --  ClearScreen, DrawPixel, DrawHorizontalLine, DrawVerticalLine
   --  and DrawString, on the buffer
   procedure Clear (S : in out Screen);
   procedure Draw_Pixel
     (S : in out Screen; X, Y : Coordinate; On : Boolean := True);
   procedure Draw_Horizontal_Line
     (S : in out Screen; X, Y : Coordinate; Length : Natural;
      On : Boolean := True);
   procedure Draw_Vertical_Line
     (S : in out Screen; X, Y : Coordinate; Length : Natural;
      On : Boolean := True);
   procedure Draw_String
     (S : in out Screen; X, Y : Coordinate; Text : String;
      On : Boolean := True);

   --  Flush: the window, then one transfer of the data control
   --  byte and 128 bytes a page
   procedure Flush (S : in out Screen; Stat : out Status);

   function Buffer_Of (S : Screen) return Frame_Buffer;
private
   type Screen
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
      Frame : Frame_Buffer := [others => 0];
   end record;
end Keel.Device.OLED.SSD1306;
