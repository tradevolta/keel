# A sensor logger

This recipe combines five components into a complete data logger for
the Pico 2 W:

| Part | Component | Page |
|---|---|---|
| BME280 on I2C0 | `Keel.Drivers.BME280.I2C` over `Keel.Bus.I2C.RP2350` | [BME280](../drivers/bme280.md) |
| microSD card on SPI1 | `Keel.FS.SD_SPI` over `Keel.Bus.SPI.RP2350` | [Storage](../libraries/fs.md) |
| CSV file | `Keel.FS.FAT` | [Storage](../libraries/fs.md) |
| Date and time | `Keel.RTC.RP2350` (the always-on timer) and `Keel.RTC.Split` | [Real-time clock](../hal/rtc.md) |
| Heartbeat LED | `Keel.GPIO.RP2350` | [GPIO](../hal/gpio.md) |

Every 10 seconds it reads the sensor, writes a line such as

```text
2026-12-06 09:00:10,21.37, 101325,45.12
```

to `LOG.CSV`, syncs the file so a power cut loses at most the line
being written, prints the line on the RTT console and blinks the LED.
The file's modification time comes from the same clock.

## Wiring

| Pico 2 W | Connects to |
|---|---|
| GP4 (SDA), GP5 (SCL), 3V3, GND | BME280 breakout (STEMMA QT/Qwiic has pull-ups) |
| GP10 (SCK), GP11 (MOSI), GP12 (MISO), GP17 (CS), 3V3, GND | microSD breakout (SPI mode) |
| GP15 | LED through 330 ohm to GND |

Format the card FAT32 on a computer first.

## The program

```ada title="examples/docs_pico2w/src/sensor_logger.adb"
--8<-- "examples/docs_pico2w/src/sensor_logger.adb"
```

It's in `examples/docs_pico2w`, so `alr build` there makes
`bin/sensor_logger`. To make it the main program of your own crate,
follow [Your own application crate](new-crate.md) and add `keel_fs` to
its dependencies, pins and project file.

## Ideas to extend it

- **Set the clock from a command**: add a `keel_cli` shell with a `date`
  command that calls `Keel.RTC.RP2350.Set (Join (...))`. See
  [Command shell](../libraries/cli.md).
- **Sleep between readings**: replace the last `Wait_Until` with
  `Keel.Power.RP2350.Wait_Until` and a policy. See
  [Power and sleep](../hal/power.md).
- **Keep settings in flash**: store the interval with `Keel.FS.KV`.
- **Survive hangs**: start the [watchdog](../hal/watchdog.md) and feed it
  once per loop.
- **Show the readings**: add an SSD1306 on the same I2C bus. See
  [SSD1306](../drivers/ssd1306.md).
