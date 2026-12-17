# device_held_pico2w (experimental)

An ST7789 panel, an MCP2515 and TB6612 channel A on a Raspberry Pi
Pico 2 W, each through `Keel.Device`. The panel is painted in three
bands (the last by DMA), the MCP2515 sends a frame in loopback and
reads it back, and the motor ramps up to full speed in steps of 25 %
and back to 0. Everything is printed on `Keel.Trace`.

```
alr -n build
```

## Wiring

| Device | Pico 2 W pins |
|---|---|
| ST7789 (Adafruit 1.3" 240x240) | SPI1: SCK GP10, SI GP11, SO GP12, TCS GP13, D/C GP9, RST GP8; VCC 3V3, GND |
| MCP2515 module (8 MHz crystal) | SPI0: SCK GP18, SI GP19, SO GP20, CS GP17; VCC 3V3, GND (loopback needs no CAN wiring) |
| TB6612 channel A | PWMA GP2, AIN1 GP3, AIN2 GP4, STBY GP5; VCC 3V3, VM motor supply, GND common; motor on AO1/AO2 |

Size: text 39588, data 184, bss 10528 bytes.
