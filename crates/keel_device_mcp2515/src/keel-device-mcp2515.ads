--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.MCP2515 (experimental): Microchip's stand-alone CAN
--  controller on SPI, the parts that need no bus, after
--  nanoFramework's Iot.Device.Mcp25xxx. Can Frames, identifiers,
--  bit rates and modes are Keel.Bus.CAN's; this adds the crystal
--  choices. The driver: Keel.Drivers.MCP2515 (data sheet
--  DS20001801K).
package Keel.Device.MCP2515
  with Pure, SPARK_Mode
is
   --  The crystals breakouts carry, in Hz
   Crystal_8MHz  : constant := 8_000_000;
   Crystal_16MHz : constant := 16_000_000;
   Crystal_20MHz : constant := 20_000_000;
end Keel.Device.MCP2515;
