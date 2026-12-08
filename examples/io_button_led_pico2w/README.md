# Button and LED on a Pico 2 W

This example is the first hardware slice of the portable Keel IO design. It
drives an external LED and reads a momentary button through `Keel.IO`, then
layers `Keel.Button` and `Keel.LED` over those lines. The application never
touches an RP2350 register or a chip pin number outside `Board`.

## Wiring

| Signal | Pico 2 W pin | Connection |
| --- | --- | --- |
| LED | GP15 | LED anode through a resistor to GP15; cathode to GND |
| Button | GP16 | One side to GP16, the other to GND |

The button uses the RP2350's internal pull-up, so it reads low when pressed.
The LED is active high. Pass an active-low `Keel.LED.Configuration` to
`Keel.LED.Initialize` in `Button_Led` if the LED is wired active low.

## Build and flash

```sh
cd examples/button_led_pico2w
alr build
```

The resulting UF2 can be produced with `picotool`:

```sh
cp bin/button_led bin/button_led.elf
picotool uf2 convert bin/button_led.elf bin/button_led.uf2
```

Hold BOOTSEL while connecting the Pico 2 W, then copy the UF2 to the mounted
`RP2350` volume. With a CMSIS-DAP probe, OpenOCD can program the ELF directly:

```sh
openocd -f interface/cmsis-dap.cfg -f target/rp2350.cfg \
  -c "program bin/button_led.elf verify reset exit"
```

## Behavior

After reset the LED emits three short boot pulses, then turns off.

| Gesture | Result |
| --- | --- |
| Press and hold | LED on while held |
| Release | LED off |
| Single click | Toggle the LED |
| Double-click | Start a 250 ms, 50% duty blink |
| Hold for 800 ms | LED on |

The button state machine debounces for 20 ms, waits 300 ms to distinguish a
single click from a double-click, and emits `Hold` once per press after 800 ms.

## Startup requirement

`Keel.Time.Bare` uses TIMER0 alarm 3 and exports its handler as `keel_isr_3`.
The example must therefore use Keel's own startup and vector table:

```toml
keel_rp2350.Startup = "keel"
```

With `Startup = "runtime"`, the Ada runtime's vector table sends IRQ 3 to the
default trap instead of the Keel handler, and `Wait_Until` never returns. This
was the only bring-up defect found on hardware; the IO, button, and LED layers
themselves worked unchanged.

## Hardware verification

Verified on 2026-12-08 with a Pico 2 W (RP2350, revision 2), an external LED on
GP15, and a button from GP16 to GND. All five behaviors in the table passed,
including the three-pulse boot signal and the double-click blink.
