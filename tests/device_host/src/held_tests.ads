--  SPDX-License-Identifier: Apache-2.0
--  The SPI chip-select hold and DMA stream, the PWM handle, and the
--  ST7789, MCP2515 and TB6612 bindings on the host: the ST7789 on
--  Keel.Bus.SPI.Fake with tests/spi_host's panel model, the MCP2515
--  on tests/can_host's model, the TB6612 on fake output lines and a
--  fake PWM output.
package Held_Tests is
   procedure Run (Failures : in out Natural);
end Held_Tests;
