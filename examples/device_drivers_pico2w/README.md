# device_drivers_pico2w (experimental)

An SHT4x, a VEML7700, an INA219 and a 24LC32A on a Raspberry Pi
Pico 2 W's I2C0, each on its own `Keel.Device.I2C_Bus` handle and
binding. At start it counts boots in the EEPROM's first byte; then
each second it prints temperature, humidity, light, bus voltage and
current on `Keel.Trace`.

```
alr -n build
```

## Wiring

All four share one bus at 400 kHz. Most breakouts already carry
pull-ups; with bare chips, fit 4.7 kOhm from SDA and SCL to 3V3.

| Pico 2 W | Signal | SHT4x | VEML7700 | INA219 | 24LC32A |
|---|---|---|---|---|---|
| pin 36 (3V3 OUT) | 3.3 V | VDD | VDD | VCC | VCC (8) |
| pin 38 (GND) | ground | VSS | GND | GND | VSS (4), A0-A2 (1-3), WP (7) |
| pin 6 (GP4) | SDA | SDA | SDA | SDA | SDA (5) |
| pin 7 (GP5) | SCL | SCL | SCL | SCL | SCL (6) |

Addresses: SHT4x 0x44 (0x45 on an SHT40-BD1B: change it in
`drivers.adb`), VEML7700 0x10, INA219 0x40 (A0, A1 to GND), 24LC32A
0x50. The INA219's VIN+ and VIN- go in series with the load on its
high side; the code assumes the usual 0.1 Ohm shunt.

Size: text 27592, data 160, bss 8880 bytes.
