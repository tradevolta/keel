--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.EEPROM_24LC: Microchip's 24LC32A and the I2C EEPROMs
--  like it with a two-byte address (24LC32A to 24LC512). A write
--  stays inside one page; the chip then programs for up to 5 ms and
--  refuses its address until done, so the driver polls for an ACK.
with Keel.Bus.I2C; use Keel.Bus.I2C;
with Keel.Time;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
   with package Timer is new Keel.Time.Clock_Signature (<>);
   --  The 24LC32A: 4 KB in pages of 32 bytes (datasheet DS20001713)
   Size : Positive := 4_096;
   Page : Positive := 32;
package Keel.Drivers.EEPROM_24LC
  with SPARK_Mode
is
   --  The bus's status, not Keel.Status
   subtype Status is Keel.Bus.I2C.Status;

   --  A0, A1 and A2 tied low
   Default_Address : constant Device_Address := 16#50#;

   --  The longest write cycle, and how long the driver polls, in
   --  microseconds
   Write_Cycle : constant := 5_000;
   Poll_Limit : constant := 10_000;

   function Geometry_OK return Boolean is
     (Size in 128 .. 65_536 and then Page in 8 .. 128
      and then Size mod Page = 0);

   --  How much of a write of Length bytes at Offset fits before the
   --  page ends. Past it the chip would wrap to the page's start and
   --  write over what is there.
   function Chunk (Offset, Length : Natural) return Positive is
     (Natural'Min (Length, Page - Offset mod Page))
     with Pre => Geometry_OK and then Length >= 1,
          Post => Chunk'Result <= Length
                  and then Offset mod Page + Chunk'Result <= Page;

   --  Read Data'Length bytes from Offset
   procedure Read
     (Port : in out Bus.Controller;
      Offset : Natural;
      Data : out Byte_Array;
      Stat : out Status;
      Addr : Device_Address := Default_Address)
     with Pre => Geometry_OK and then Data'Length in 1 .. Size
                 and then Offset <= Size - Data'Length;

   --  Write Data at Offset, a page or less at a time, each followed
   --  by polling until the chip acknowledges again. Timeout: it was
   --  still busy after Poll_Limit.
   procedure Write
     (Port : in out Bus.Controller;
      Offset : Natural;
      Data : Byte_Array;
      Stat : out Status;
      Addr : Device_Address := Default_Address)
     with Pre => Geometry_OK and then Data'Length in 1 .. Size
                 and then Offset <= Size - Data'Length;
end Keel.Drivers.EEPROM_24LC;
