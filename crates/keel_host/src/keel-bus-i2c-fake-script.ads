--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.I2C.Fake.Script: a device that follows a script. The test
--  lists the transfers it expects at one address, in order: a write
--  of exactly these bytes, a read answered with these bytes, or an
--  address the device won't acknowledge. Each transfer the driver
--  makes is checked against the next step. The first difference is
--  kept as a message, and the device then refuses everything, so a
--  driver that goes wrong stops there.
package Keel.Bus.I2C.Fake.Script is
   Max_Steps : constant := 32;
   Max_Bytes : constant := 16;

   --  Forget the old script and answer at Addr
   procedure Attach (Addr : Device_Address);

   procedure Expect_Write (Data : Byte_Array)
     with Pre => Data'Length in 1 .. Max_Bytes;
   procedure Expect_Read (Reply : Byte_Array)
     with Pre => Reply'Length in 1 .. Max_Bytes;
   --  The next address phase gets no acknowledge
   procedure Expect_Nack;

   --  Every step taken, and nothing went wrong
   function Done return Boolean;
   --  Steps taken so far, and steps in the script
   function Taken return Natural;
   function Steps return Natural;
   --  The first difference, or "" if none
   function Problem return String;
end Keel.Bus.I2C.Fake.Script;
