--  SPDX-License-Identifier: Apache-2.0
--  A controller that only counts, so that the generic I2C units can
--  be instantiated and proved
with Keel.Bus.I2C; use Keel.Bus.I2C;

package Stub_Bus
  with SPARK_Mode
is
   type Controller is limited record
      Calls : Natural := 0;
   end record;

   procedure Write
     (Bus : in out Controller; To : Device_Address; Data : Byte_Array;
      Stat : out Status);
   procedure Read
     (Bus : in out Controller; From : Device_Address;
      Data : out Byte_Array; Stat : out Status);
   procedure Write_Read
     (Bus : in out Controller; To : Device_Address;
      Command : Byte_Array; Data : out Byte_Array; Stat : out Status);

   package Sig is new Controller_Signature
     (Controller, Write, Read, Write_Read);
end Stub_Bus;
