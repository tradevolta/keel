# Button and LED on a Pico 2 W (experimental)

A button and an LED through the experimental `Keel.Device` crates,
which follow .NET nanoFramework's `System.Device.Gpio` and
`Iot.Device.Button`. `button_led.adb` names no chip and no pin: the
same file runs on the NUCLEO-G474RE in `../device_button_led_nucleo`.
Only `Board` changes.

## Wiring

| Signal | Pico 2 W pin | Connection |
| --- | --- | --- |
| LED | GP15 | LED anode through a resistor to GP15; cathode to GND |
| Button | GP16 | One side to GP16, the other to GND |

The button uses the RP2350's internal pull-up, so it reads low when
pressed. The LED is lit when GP15 is high.

## Build and flash

```sh
cd examples/device_button_led_pico2w
alr build
cp bin/button_led bin/button_led.elf
picotool uf2 convert bin/button_led.elf bin/button_led.uf2
```

Hold BOOTSEL while connecting the Pico 2 W and copy the UF2 to the
`RP2350` volume, or program the ELF with a CMSIS-DAP probe:

```sh
openocd -f interface/cmsis-dap.cfg -f target/rp2350.cfg \
  -c "program bin/button_led.elf verify reset exit"
```

## What it does

After reset the LED blinks three times. The button is polled every
10 ms and debounced over two polls (20 ms).

| Event (as in nanoFramework) | Result |
| --- | --- |
| `Press` (on each release) | Toggle the LED |
| `Double_Press` (two releases within 400 ms) | Blink, 250 ms at 50% |
| `Holding_Started` (held 1 s) | LED on |
| `Holding_Completed` (released after a hold) | LED off |

As in nanoFramework, every release is a `Press`, so a double press
toggles twice before it blinks, and a hold ends with `Press` then
`Holding_Completed`.

## Startup requirement

`Keel.Time.Bare` uses TIMER0 alarm 3 through Keel's own vector table,
so the manifest sets `keel_rp2350.Startup = "keel"`. With the
runtime's startup, `Wait_Until` never returns.

## Hardware status

Not run on hardware in this form. PR #1's version of this example
(the same wiring, the earlier `Keel.IO` API) passed on a Pico 2 W
(RP2350, revision 2) on 2026-12-08. Bench checks for this one:
the three boot blinks; toggle on each release; blink on a double
press; on at 1 s held and off on release; GP16 held at reset gives a
`Button_Down` and no spurious `Press`.
