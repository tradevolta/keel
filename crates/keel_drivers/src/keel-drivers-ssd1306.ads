--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.SSD1306: Solomon Systech's OLED controller, as on a
--  128 x 64 monochrome module (datasheet rev. 1.1, April 2008, with
--  its charge pump application note rev. 0.4). Over I2C, every
--  transfer starts with a control byte: 0x00 says commands follow,
--  0x40 that display data follows (8.1.5). The display RAM is eight
--  pages of 128 bytes; bit n of a byte is row 8 * page + n (8.7).
with Keel.Bus.I2C; use Keel.Bus.I2C;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Drivers.SSD1306
  with SPARK_Mode
is
   --  "0111100" or "0111101" by the SA0 pin (8.1.5)
   Address_SA0_Low  : constant Device_Address := 16#3C#;
   Address_SA0_High : constant Device_Address := 16#3D#;

   Width  : constant := 128;
   Height : constant := 64;
   Pages  : constant := Height / 8;

   subtype Column is Natural range 0 .. Width - 1;
   subtype Row is Natural range 0 .. Height - 1;
   subtype Page is Natural range 0 .. Pages - 1;

   type Frame is array (Page, Column) of Byte;

   --  The start-up sequence: the datasheet's software flow (charge
   --  pump note, Figure 2), in the order and with the values
   --  Adafruit's library (2.5.17) sends to a 128 x 64 module with
   --  the internal charge pump, plus horizontal addressing
   Init_Sequence : constant Byte_Array :=
     [16#AE#,           --  display off
      16#D5#, 16#80#,   --  clock divide ratio and oscillator
      16#A8#, 16#3F#,   --  multiplex ratio: 64 rows
      16#D3#, 16#00#,   --  display offset 0
      16#40#,           --  start line 0
      16#8D#, 16#14#,   --  charge pump on
      16#20#, 16#00#,   --  horizontal addressing mode
      16#A1#,           --  column 127 is SEG0
      16#C8#,           --  scan COM63 to COM0
      16#DA#, 16#12#,   --  alternative COM pins (the reset value)
      16#81#, 16#CF#,   --  contrast
      16#D9#, 16#F1#,   --  pre-charge period
      16#DB#, 16#40#,   --  VCOMH deselect level
      16#A4#,           --  show the RAM
      16#A6#,           --  normal, not inverse
      16#AF#];          --  display on

   type Device is limited private;

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status;

   --  Send the start-up sequence; the display shows what its RAM
   --  holds, so Flush a frame next
   --  Dev is in out: it is a limited private object that lives
   --  across calls. Initialize sets every field, so GNATprove notes
   --  that it reads none.
   pragma Warnings
     (GNATprove, Off, "unused initial value of ""Dev""");
   procedure Initialize
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Address_SA0_Low);
   pragma Warnings
     (GNATprove, On, "unused initial value of ""Dev""");

   procedure Clear (F : out Frame);

   procedure Set
     (F : in out Frame; X : Column; Y : Row; On : Boolean := True);

   function Is_Set (F : Frame; X : Column; Y : Row) return Boolean;

   --  Send the whole frame: a column and page window, then one
   --  transfer of 129 bytes, the control byte and one page, per page
   procedure Flush
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      F    : Frame;
      Stat : out Reading_Status);

   --  Send one page of the frame: a window of that page, then the
   --  control byte and its 128 bytes. Eight calls send a frame in
   --  slices, for a program that can't hold the bus for a whole one.
   procedure Flush_Page
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      F    : Frame;
      P    : Page;
      Stat : out Reading_Status);
private
   type Device is limited record
      Addr : Device_Address := Address_SA0_Low;
      Last : Keel.Bus.I2C.Status := Ok;
   end record;

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status
   is (Dev.Last);
end Keel.Drivers.SSD1306;
