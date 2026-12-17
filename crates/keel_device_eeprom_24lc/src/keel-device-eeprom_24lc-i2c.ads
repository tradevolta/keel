--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.EEPROM_24LC.I2C (experimental): a 24LC EEPROM on any
--  Keel.Device.I2C_Bus device, after nanoFramework's At24cxx (Read,
--  Write, ReadByte, WriteByte). Keel.Drivers.EEPROM_24LC does the
--  work through Keel.Device.I2C_Bus.Controller_View: it splits a
--  write at page ends and polls the chip until its write cycle ends.
--  It needs a clock for that, so this is a generic: the clock and the
--  part's size and page (Part_24LC32A by default).
--
--  Reads go out in pieces of up to Read_Chunk bytes, inside one
--  I2C transfer's limit.
with Keel.Bus.I2C;
with Keel.Time;
with Keel.Device.I2C_Bus;

generic
   with package Timer is new Keel.Time.Clock_Signature (<>);
   Size : Positive := 4_096;
   Page : Positive := 32;
package Keel.Device.EEPROM_24LC.I2C
  with SPARK_Mode => Off
is
   subtype Byte is Keel.Bus.I2C.Byte;
   subtype Byte_Array is Keel.Bus.I2C.Byte_Array;

   Read_Chunk : constant := 128;

   type Memory
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Read a byte at 0: the chip is there. Invalid_Config: Size and
   --  Page aren't a 24LC geometry. Io_Error: no answer.
   procedure Open (M : in out Memory; Stat : out Status);
   function Is_Open (M : Memory) return Boolean;
   function Size_Of (M : Memory) return Positive;
   function Page_Size_Of (M : Memory) return Positive;

   --  Invalid_Config: the bytes don't lie in the part
   procedure Read
     (M : in out Memory; Address : Natural; Data : out Byte_Array;
      Stat : out Status);
   --  Io_Error with Last_Bus_Status Timeout: the chip stayed busy
   procedure Write
     (M : in out Memory; Address : Natural; Data : Byte_Array;
      Stat : out Status);
   procedure Read_Byte
     (M : in out Memory; Address : Natural; Value : out Byte;
      Stat : out Status);
   procedure Write_Byte
     (M : in out Memory; Address : Natural; Value : Byte;
      Stat : out Status);

   function Last_Bus_Status (M : Memory) return Keel.Bus.I2C.Status;

private
   type Memory
     (Device : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
      Last : Keel.Bus.I2C.Status := Keel.Bus.I2C.Ok;
   end record;
end Keel.Device.EEPROM_24LC.I2C;
