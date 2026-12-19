--  SPDX-License-Identifier: Apache-2.0
--  Keel.Boards.Nucleo_G474RE: the ST NUCLEO-G474RE (STM32G474RE in
--  LQFP64). The pins are the ones the book wires: the user LED LD2,
--  the console on LPUART1 through the ST-LINK (Volume 1, Chapter
--  15's port), the I2C sensors on I2C1 (Volume 2, Chapter 1's port)
--  and the SPI display on SPI1 (Volume 1, Chapter 16's port). The
--  board has no CYW43439. The memory map is
--  ld/nucleo_g474re/memory.toml.
with Keel.Boards;  use Keel.Boards;

package Keel.Boards.Nucleo_G474RE
  with Pure, SPARK_Mode
is
   Name : constant String := "NUCLEO-G474RE";

   --  Capabilities. 52 pins of the LQFP64 are I/O pins (STM32G474
   --  datasheet, Table 12). The STM32G4 has no PIO, and the board
   --  has no radio.
   GPIO_Count : constant := 52;
   Has_PIO    : constant Boolean := False;
   Has_WiFi   : constant Boolean := False;
   Has_BLE    : constant Boolean := False;

   --  LD2, the user LED, on PA5
   LED : constant ST_Pin := (A, 5);

   --  The console: LPUART1 on PA2 (TX) and PA3 (RX)
   Console_TX : constant ST_Pin := (A, 2);
   Console_RX : constant ST_Pin := (A, 3);

   --  I2C1 on the Arduino header: SDA on D14 (PB9), SCL on D15 (PB8)
   I2C_SDA : constant ST_Pin := (B, 9);
   I2C_SCL : constant ST_Pin := (B, 8);

   --  SPI1 on the Arduino header: SCK on D13 (PA5), MISO on D12
   --  (PA6), MOSI on D11 (PA7), the display's chip select on D10
   --  (PB6)
   SPI_SCK  : constant ST_Pin := (A, 5);
   SPI_MISO : constant ST_Pin := (A, 6);
   SPI_MOSI : constant ST_Pin := (A, 7);
   SPI_CS   : constant ST_Pin := (B, 6);
end Keel.Boards.Nucleo_G474RE;
