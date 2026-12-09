--  SPDX-License-Identifier: Apache-2.0
--  A host I2C target with an MCP23017-shaped register file. It is
--  deliberately small: enough to test address binding, register
--  reads and writes, and injected bus failures.
with Keel.Bus.I2C;

package Fake_I2C
  with SPARK_Mode => Off
is
   use type Keel.Bus.I2C.Byte;

   type Register_File is array (Keel.Bus.I2C.Byte) of Keel.Bus.I2C.Byte;

   type Controller is limited record
      Address : Keel.Bus.I2C.Device_Address := 16#20#;
      --  MCP23017 power-on defaults: IODIRA/IODIRB 0xFF (all inputs)
      Regs    : Register_File :=
        [16#00# => 16#FF#, 16#01# => 16#FF#, others => 0];
      Pointer : Keel.Bus.I2C.Byte := 0;
      Writes  : Natural := 0;
      Failing : Boolean := False;
      Skip    : Natural := 0;  --  transfers to let through before failing
      Failure : Keel.Bus.I2C.Status := Keel.Bus.I2C.Bus_Stuck;
   end record;

   procedure Fail_Next
     (C : in out Controller; Stat : Keel.Bus.I2C.Status);
   --  Let the next Count transfers through, then fail one
   procedure Fail_After
     (C : in out Controller; Count : Natural;
      Stat : Keel.Bus.I2C.Status);
   procedure Set_Register
     (C : in out Controller;
      Reg : Keel.Bus.I2C.Byte;
      Value : Keel.Bus.I2C.Byte);
   function Register
     (C : Controller; Reg : Keel.Bus.I2C.Byte) return Keel.Bus.I2C.Byte;

   procedure Write
     (Bus  : in out Controller;
      To   : Keel.Bus.I2C.Device_Address;
      Data : Keel.Bus.I2C.Byte_Array;
      Stat : out Keel.Bus.I2C.Status);
   procedure Read
     (Bus  : in out Controller;
      From : Keel.Bus.I2C.Device_Address;
      Data : out Keel.Bus.I2C.Byte_Array;
      Stat : out Keel.Bus.I2C.Status);
   procedure Write_Read
     (Bus     : in out Controller;
      To      : Keel.Bus.I2C.Device_Address;
      Command : Keel.Bus.I2C.Byte_Array;
      Data    : out Keel.Bus.I2C.Byte_Array;
      Stat    : out Keel.Bus.I2C.Status);
end Fake_I2C;
