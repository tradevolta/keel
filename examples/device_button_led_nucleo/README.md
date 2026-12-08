# Button and LED on a NUCLEO-G474RE (experimental)

The same program as `../device_button_led_pico2w`, on the
NUCLEO-G474RE: `button_led.adb` is the same file, and `Board` names
the STM32G474's pins. Nothing to wire: it uses the board's own user
button and LED.

| Signal | Pin | On the board |
| --- | --- | --- |
| LED | PA5 | LD2, the green user LED, lit when high |
| Button | PC13 | B1, the blue user button, high when pressed (the board has its own pull-down) |

The controller numbers pins sixteen to a port, so PA5 is 5 and PC13
is 45: `Keel.Device.Gpio.STM32G4.Number_Of (C, 13)`.

## Build and flash

```sh
cd examples/device_button_led_nucleo
alr build
openocd -f interface/stlink.cfg -f target/stm32g4x.cfg \
  -c "program bin/button_led verify reset exit"
```

SYSCLK runs at 150 MHz from HSI16 through the PLL, and SysTick drives
`Keel.Time.Bare`, so the manifest sets `keel_stm32g4.Startup = "keel"`.

## What it does

The same as on the Pico 2 W: three blinks at reset, then `Press`
toggles LD2, `Double_Press` blinks it, `Holding_Started` lights it
and `Holding_Completed` puts it out.

## Hardware status

Not run on hardware. Bench checks: the three boot blinks on LD2;
toggle on each B1 release; blink on a double press; on at 1 s held
and off on release; B1 bounce doesn't give extra presses at a 20 ms
debounce.
