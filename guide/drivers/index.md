# Device drivers

`keel_drivers` has one package per device. Each driver is a **generic
over a signature** (see [Crates and layers](../concepts/crates.md#signatures-how-drivers-stay-portable)),
so it never names a chip: the same BME280 driver runs on the Pico 2 W,
the NUCLEO and a fake bus in a host test.

| Device | What | Bus | Page |
|---|---|---|---|
| BME280 | Pressure, temperature, humidity | I2C | [BME280](bme280.md) |
| SHT40/41/45 | Temperature, humidity | I2C | [SHT4x](sht4x.md) |
| VEML7700 | Ambient light, auto-ranging | I2C | [VEML7700](veml7700.md) |
| INA219 | Current, voltage, power | I2C | [INA219](ina219.md) |
| DS18B20 | Temperature probes | 1-Wire | [DS18B20](ds18b20.md) |
| WS2812 | RGB LED chains | PIO | [WS2812](ws2812.md) |
| SSD1306 | 128x64 OLED | I2C | [SSD1306](ssd1306.md) |
| ST7789 | 240x240 colour TFT | SPI + DMA | [ST7789](st7789.md) |
| MCP2515 | CAN controller | SPI | [MCP2515](mcp2515.md) |
| 24LC32A .. 24LC512 | EEPROM | I2C | [24LC EEPROM](eeprom.md) |
| TB6612FNG | DC motor H-bridge | GPIO + PWM | [TB6612FNG](tb6612.md) |

All drivers report errors through a status (often
`Keel.Drivers.Reading_Status`) and never raise exceptions. Many split a
measurement into **Start** and **Collect** (or **Step**) and tell you how
long to wait in between, so your program decides how to wait: sleep,
do other work, or yield to another task.

Every example on these pages uses the Pico 2 W pins listed in its header
comment. To use a driver on the NUCLEO, instantiate it with the NUCLEO's
controller instead, as the
[NUCLEO I2C example](../hal/i2c.md#example-scan-and-read-a-bme280-nucleo-g474re)
does for the BME280.

To use a community driver written for the Ada Drivers Library, see
[Ada Drivers Library](../libraries/adl.md).
