--  SPDX-License-Identifier: Apache-2.0
--  Keel.ADL_Compat.I2C: any Keel I2C controller as a HAL.I2C.I2C_Port.
--  Two conventions differ. HAL.I2C's address is the 7-bit address
--  shifted left, as it appears in the first byte on the wire, so
--  drivers pass 2 * 16#76#; Keel's is the 7-bit address itself.
--  And HAL's Timeout, in milliseconds, is ignored: a Keel controller
--  has its own, and reports it as a Status.
with HAL;
with HAL.I2C;
with Keel.Bus.I2C;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.ADL_Compat.I2C is
   type Port (Ctrl : not null access Bus.Controller) is
     limited new HAL.I2C.I2C_Port with null record;

   overriding procedure Master_Transmit
     (This    : in out Port;
      Addr    : HAL.I2C.I2C_Address;
      Data    : HAL.I2C.I2C_Data;
      Status  : out HAL.I2C.I2C_Status;
      Timeout : Natural := 1000);

   overriding procedure Master_Receive
     (This    : in out Port;
      Addr    : HAL.I2C.I2C_Address;
      Data    : out HAL.I2C.I2C_Data;
      Status  : out HAL.I2C.I2C_Status;
      Timeout : Natural := 1000);

   overriding procedure Mem_Write
     (This          : in out Port;
      Addr          : HAL.I2C.I2C_Address;
      Mem_Addr      : HAL.UInt16;
      Mem_Addr_Size : HAL.I2C.I2C_Memory_Address_Size;
      Data          : HAL.I2C.I2C_Data;
      Status        : out HAL.I2C.I2C_Status;
      Timeout       : Natural := 1000);

   overriding procedure Mem_Read
     (This          : in out Port;
      Addr          : HAL.I2C.I2C_Address;
      Mem_Addr      : HAL.UInt16;
      Mem_Addr_Size : HAL.I2C.I2C_Memory_Address_Size;
      Data          : out HAL.I2C.I2C_Data;
      Status        : out HAL.I2C.I2C_Status;
      Timeout       : Natural := 1000);
end Keel.ADL_Compat.I2C;
