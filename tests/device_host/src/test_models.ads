--  SPDX-License-Identifier: Apache-2.0
--  Devices the bus tests play: an SPI device that answers each byte
--  with its complement, and an SSD1306 model on Keel.Bus.I2C.Fake
--  that keeps the commands it gets and writes display data into its
--  RAM the way the controller does in horizontal addressing mode
--  (datasheet rev. 1.1, 10.1.3 to 10.1.5).
with Interfaces; use Interfaces;
with Keel.Bus.I2C;
with Keel.Bus.SPI;

package Test_Models is
   function Invert
     (Who : Keel.Bus.SPI.Device_Number; Sent : Unsigned_8)
     return Unsigned_8;

   type Ram_Array is array (0 .. 1_023) of Unsigned_8;
   type Command_Log is array (1 .. 128) of Unsigned_8;

   Ram : Ram_Array := [others => 16#AA#];
   Commands : Command_Log := [others => 0];
   Command_Count : Natural := 0;

   procedure Reset_Oled;

   procedure Oled_Write
     (Addr : Keel.Bus.I2C.Device_Address;
      Data : Keel.Bus.I2C.Byte_Array;
      Ack : out Boolean);
   procedure Oled_Read
     (Addr : Keel.Bus.I2C.Device_Address;
      Data : out Keel.Bus.I2C.Byte_Array;
      Ack : out Boolean);
end Test_Models;
