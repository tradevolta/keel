--  SPDX-License-Identifier: Apache-2.0
--  Registers behind an I2C address, the way most sensors lay them
--  out: write the register's number, then read or write its bytes.
--  Probe and Scan find who is on the bus.
generic
   with package Bus is new Controller_Signature (<>);
package Keel.Bus.I2C.Registers
  with SPARK_Mode
is
   subtype Word is Interfaces.Unsigned_16;
   type Byte_Order is (MSB_First, LSB_First);

   --  Read Data'Length bytes from Reg up: a write of Reg, a repeated
   --  START and a read
   procedure Read
     (Port : in out Bus.Controller;
      Dev  : Device_Address;
      Reg  : Byte;
      Data : out Byte_Array;
      Stat : out Status)
     with Pre => Data'Length in 1 .. Max_Transfer;

   procedure Read_8
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : out Byte;
      Stat  : out Status);

   procedure Read_16
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : out Word;
      Stat  : out Status;
      Order : Byte_Order := MSB_First);

   --  Write Data to Reg up, in one transfer
   procedure Write
     (Port : in out Bus.Controller;
      Dev  : Device_Address;
      Reg  : Byte;
      Data : Byte_Array;
      Stat : out Status)
     with Pre => Data'Length in 1 .. Max_Transfer - 1;

   procedure Write_8
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : Byte;
      Stat  : out Status);

   procedure Write_16
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : Word;
      Stat  : out Status;
      Order : Byte_Order := MSB_First);

   --  Is anything at Dev? A one-byte read, which every device in this
   --  book answers, as the Raspberry Pi SDK's bus scan does. Present
   --  is False if nothing acknowledged; Stat says why the bus failed.
   procedure Probe
     (Port    : in out Bus.Controller;
      Dev     : Device_Address;
      Present : out Boolean;
      Stat    : out Status)
     with Post => (if Present then Stat = Ok);

   type Presence is array (Device_Address) of Boolean;

   --  Probe every address from 0x08 to 0x77. Stops at the first
   --  failure that isn't No_Device and says which.
   procedure Scan
     (Port  : in out Bus.Controller;
      Found : out Presence;
      Count : out Natural;
      Stat  : out Status)
     with Post => Count <= Presence'Length;

   --  For drivers written against a 16-bit register bus with a plain
   --  Keel.Status, such as Keel.Drivers.INA219: any failure of the
   --  bus is Timeout, and an address outside 0x08 .. 0x77 or a value
   --  over 16 bits is Not_Supported
   procedure Read_Word
     (Port     : in out Bus.Controller;
      Address  : Natural;
      Register : Natural;
      Value    : out Natural;
      Stat     : out Keel.Status)
     with Post => Value <= 16#FFFF#;

   procedure Write_Word
     (Port     : in out Bus.Controller;
      Address  : Natural;
      Register : Natural;
      Value    : Natural;
      Stat     : out Keel.Status);
end Keel.Bus.I2C.Registers;
