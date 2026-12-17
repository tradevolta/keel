--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.I2C_Bus.Controller_View (experimental): an I2C_Handle
--  seen as a Keel.Bus.I2C controller, so the drivers in keel_drivers,
--  each a generic over Keel.Bus.I2C.Controller_Signature, run on a
--  device handle unchanged: their proved logic is reused, not
--  rewritten. Signature is that view; a binding instantiates its
--  driver with it and passes the handle as the "controller".
--
--  The handle owns the address: a transfer to any other address is
--  Refused. A handle that isn't open answers No_Device; an
--  Io_Error gives back the bus's own result (Last_Bus_Status); any
--  other refusal (a length out of range) is Refused.
with Keel.Bus.I2C;

package Keel.Device.I2C_Bus.Controller_View
  with SPARK_Mode => Off
is
   procedure Write
     (D : in out I2C_Handle'Class;
      To : Keel.Bus.I2C.Device_Address;
      Data : Byte_Array;
      Stat : out Keel.Bus.I2C.Status);
   procedure Read
     (D : in out I2C_Handle'Class;
      From : Keel.Bus.I2C.Device_Address;
      Data : out Byte_Array;
      Stat : out Keel.Bus.I2C.Status);
   procedure Write_Read
     (D : in out I2C_Handle'Class;
      To : Keel.Bus.I2C.Device_Address;
      Command : Byte_Array;
      Data : out Byte_Array;
      Stat : out Keel.Bus.I2C.Status);

   package Signature is new Keel.Bus.I2C.Controller_Signature
     (I2C_Handle'Class, Write, Read, Write_Read);
end Keel.Device.I2C_Bus.Controller_View;
