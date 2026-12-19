--  SPDX-License-Identifier: Apache-2.0
--  Keel.Boards.Pico_2_W: the Raspberry Pi Pico 2 W (RP2350A). The
--  pins are the ones the book wires: the LED on GP15 (Volume 1,
--  Chapter 1), the console on UART0 (Volume 1, Chapter 15), the I2C
--  sensors on I2C0 (Volume 2, Chapter 1) and the SPI display on SPI1
--  (Volume 1, Chapter 16). The CYW43439 pins are from the Pico 2 W
--  datasheet, section 3.8 and the list of pins used for internal
--  board functions. The memory map is ld/pico2w/memory.toml.
with Keel.Boards;  use Keel.Boards;

package Keel.Boards.Pico_2_W
  with Pure, SPARK_Mode
is
   Name : constant String := "Pico 2 W";

   --  Capabilities
   GPIO_Count : constant := 30;
   Has_PIO    : constant Boolean := True;
   --  The CYW43439 has Wi-Fi and Bluetooth LE
   Has_WiFi   : constant Boolean := True;
   Has_BLE    : constant Boolean := True;

   --  The LED the book blinks, on GP15 (pin 20). The on-board LED
   --  hangs off the CYW43439, not off an RP2350 pin.
   LED : constant RP_Pin := 15;

   --  The console: UART0 on GP0 (pin 1, TX) and GP1 (pin 2, RX)
   Console_TX : constant RP_Pin := 0;
   Console_RX : constant RP_Pin := 1;

   --  I2C0: GP4 (pin 6, SDA) and GP5 (pin 7, SCL)
   I2C_SDA : constant RP_Pin := 4;
   I2C_SCL : constant RP_Pin := 5;

   --  SPI1: GP10 (pin 14, SCK), GP11 (pin 15, TX), GP12 (pin 16,
   --  RX) and GP13 (pin 17, the display's chip select)
   SPI_SCK : constant RP_Pin := 10;
   SPI_TX  : constant RP_Pin := 11;
   SPI_RX  : constant RP_Pin := 12;
   SPI_CS  : constant RP_Pin := 13;

   --  The CYW43439: GP23 powers it on, GP24 is its data line and
   --  interrupt, GP25 its chip select, GP29 its clock
   CYW43_Power_On : constant RP_Pin := 23;
   CYW43_Data     : constant RP_Pin := 24;
   CYW43_CS       : constant RP_Pin := 25;
   CYW43_Clock    : constant RP_Pin := 29;
end Keel.Boards.Pico_2_W;
