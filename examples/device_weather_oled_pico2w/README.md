# device_weather_oled_pico2w (experimental)

A BME280 and a 128 x 64 SSD1306 on one I2C bus of a Pico 2 W,
through `Keel.Device.I2c`. Every two seconds the program starts a
forced measurement, waits `Get_Measurement_Duration`, and shows
temperature, pressure and humidity on the screen and on
`Keel.Trace`.

## Wiring

| Pico 2 W | BME280 board | SSD1306 board |
| --- | --- | --- |
| 3V3(OUT), pin 36 | VIN / VCC | VCC |
| GND, pin 38 | GND | GND |
| GP4 (I2C0 SDA), pin 6 | SDA (SDI) | SDA |
| GP5 (I2C0 SCL), pin 7 | SCL (SCK) | SCL |

The BME280 must answer at 0x77 (SDO to 3V3, as on Adafruit's
board); a board with SDO to GND answers at 0x76: change the address
in `weather_oled.adb`. The SSD1306 answers at 0x3C. The bus needs
pull-ups; most breakout boards carry them. Both run at 400 kHz.

## Bench checks (not yet run)

1. Build (`alr build`), flash `bin/weather_oled`, and open the
   trace: a line like `T 21.53 C, P 1009.87 hPa, H 41.20 %` every
   two seconds, with values that make sense for the room.
2. The screen shows "Keel weather", a rule, and the three lines.
3. Breathe on the sensor: humidity and temperature rise within a
   few readings and fall back.
4. Compare the pressure with a local weather report (station
   pressure is about 12 hPa below sea level per 100 m of altitude).
5. Unplug the BME280's SDA and reset: the trace says
   `weather_oled: BME280: IO_ERROR`.
