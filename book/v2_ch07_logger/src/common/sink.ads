--  SPDX-License-Identifier: Apache-2.0
--  Where the log goes. On the Pico, FAT files on the microSD card of
--  the display board, on SPI1; the NUCLEO's SPI can't clock an SD
--  card at 400 kHz, so its lines go to the console instead.
with Keel;

package Sink is
   procedure Open (Stat : out Keel.Status);
   function Ready return Boolean;

   --  Add Line to file Name, after Header if the file is new, and
   --  sync: a power cut loses at most the line being written
   procedure Append (Name, Header, Line : String; Good : out Boolean);

   --  "microSD on SPI1, CS GP17"
   function Name return String;
   --  The card and the volume, or why there is none
   function Describe return String;
   procedure List;
   procedure Show (File_Name : String);
   function Failures return Natural;
end Sink;
