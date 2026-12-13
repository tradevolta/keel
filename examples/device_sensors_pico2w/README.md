# device_sensors_pico2w (experimental)

An MPU-6050, a DS18B20 and 8 WS2812 LEDs on a Pico 2 W, through
`Keel.Device`: `Keel.Device.MPU6050.I2C` on I2C0,
`Keel.Device.DS18B20.One_Wire` on the PIO 1-Wire bus, and
`Keel.Device.WS2812.LED_Strip` on the PIO WS2812 transport. Twice a
second the program prints acceleration, rotation and both
temperatures on `Keel.Trace`, and lights a bar of the LEDs for the
tilt along X: red one way, blue the other, all 8 at 1 g.

Size (`arm-eabi-size`, development profile): text 27908, data 276,
bss 9028 bytes.

## Wiring

| Pico 2 W | Connects to |
| --- | --- |
| 3V3(OUT), pin 36 | MPU-6050 VCC, DS18B20 VDD, the 4.7 kΩ pull-up |
| GND, pin 38 | every GND, the LED supply's too |
| GP4 (I2C0 SDA), pin 6 | MPU-6050 SDA |
| GP5 (I2C0 SCL), pin 7 | MPU-6050 SCL |
| GP22, pin 29 | DS18B20 DQ, and 4.7 kΩ to 3V3 |
| GP21, pin 27 | WS2812 DIN, through a 3.3 V to 5 V level shifter and about 330 Ω in series |
| VBUS, pin 40 | WS2812 5 V, for 8 LEDs at the example's brightness |

- The MPU-6050 answers at 0x68 with AD0 low (most GY-521 boards pull
  it low); with AD0 high it is 0x69: use `Second_I2C_Address` in
  `sensors.adb`. GY-521 boards carry their own I2C pull-ups.
- The DS18B20 is powered from VDD, not parasite power.
- The WS2812s run from 5 V. A level shifter (74AHCT125) lifts GP21
  to 5 V logic; put a 470 µF to 1000 µF capacitor across the strip's
  supply. At full white each LED can draw about 50 to 60 mA, so a
  longer chain needs its own 5 V supply, with the grounds joined.
- The 1-Wire bus runs in PIO0, state machine 0; the WS2812 signal in
  PIO1, state machine 0.

## Bench checks (not yet run)

1. Build (`alr build`), flash `bin/sensors`, open the trace: `I2C0:
   OK`, `MPU-6050: OK`, `DS18B20: OK OK`, `WS2812: OK`.
2. Flat on the bench: Z near 1000 mg, X and Y near 0, rotation near
   0 dps; the LEDs dark.
3. Tilt along +X: the red bar grows to all 8 at 90 degrees; along -X
   the bar is blue.
4. The DS18B20 reads the room in hundredths (`2131` is 21.31 C);
   hold it and it rises within a few seconds.
5. Unplug MPU-6050 SDA: the line ends `IO_ERROR`.
