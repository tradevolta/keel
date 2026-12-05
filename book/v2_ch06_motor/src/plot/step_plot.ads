--  SPDX-License-Identifier: Apache-2.0
--  Step_Plot: the OLED's picture of the loop. A line of text at the
--  top and one at the bottom, and between them the last 128
--  samples of the target (dotted) and the speed (solid), one column
--  a sample. The picture is eight pages of 128 bytes, the SSD1306's
--  own layout, so the board copies it as it is; the host test draws
--  the same bytes as a picture.
with Interfaces;

package Step_Plot is
   Width : constant := 128;
   Height : constant := 64;

   subtype Page is Natural range 0 .. 7;
   subtype Column is Natural range 0 .. Width - 1;
   type Pages is array (Page, Column) of Interfaces.Unsigned_8;

   --  Speeds in tenths of a turn a minute
   type Point is record
      Target, Speed : Integer := 0;
   end record;

   type Trace is array (Natural range <>) of Point;

   --  The plot's top, in tenths of rpm: a quarter above the largest
   --  value, rounded up to 50 rpm, and at least 100 rpm
   function Scale_Top (T : Trace) return Positive;

   --  "set 200 is 198" and "0.31A d 42%", each 16 characters at most
   function Header (Target, Speed : Integer) return String;
   function Footer (Milliamps, Duty_Percent : Integer) return String;

   procedure Draw
     (P : out Pages; T : Trace; Top_Line, Bottom_Line : String)
     with Pre => T'Length <= Width;

   function Is_Set (P : Pages; X : Column; Y : Natural) return Boolean
     with Pre => Y < Height;
end Step_Plot;
