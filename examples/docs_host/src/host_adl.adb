--  SPDX-License-Identifier: Apache-2.0
--  A Keel I2C controller as an Ada Drivers Library HAL.I2C port, so a
--  community driver written for the ADL's hal crate can use it. Here
--  the controller is the host fake, and the "driver" is a Mem_Read of
--  one register. Note the address: HAL.I2C wants it shifted left.
with Ada.Text_IO;         use Ada.Text_IO;
with HAL;                 use HAL;
with HAL.I2C;             use HAL.I2C;
with Keel.ADL_Compat.I2C;
with Keel.Bus.I2C.Fake;

procedure Host_ADL is
   package Fake renames Keel.Bus.I2C.Fake;
   package Adapter is new Keel.ADL_Compat.I2C (Fake.Signature);

   Bus    : aliased Fake.Controller;
   Port   : Adapter.Port (Bus'Access);   --  a HAL.I2C.I2C_Port
   Data   : I2C_Data (1 .. 1);
   Status : I2C_Status;
begin
   Fake.Reset_Bus;
   Fake.Open (Bus, 400_000);
   Fake.Attach_Registers (16#76#);
   Fake.Poke (16#76#, 16#D0#, [16#60#]);   --  a BME280's chip id

   --  What an ADL driver does: 7-bit address 16#76#, shifted left
   Port.Mem_Read (Addr => 2 * 16#76#, Mem_Addr => 16#D0#,
                  Mem_Addr_Size => Memory_Size_8b, Data => Data,
                  Status => Status);
   Put_Line ("HAL status " & Status'Image & ", chip id"
             & UInt8'Image (Data (1)));
   pragma Assert (Status = Ok and then Data (1) = 16#60#);
end Host_ADL;
