# Troubleshooting

## Building

**`alr` asks which toolchain to use, or can't find `arm-eabi-gcc`.**
Run `alr toolchain --select` once and pick `gnat_arm_elf` 16.1.0 (and
`gnat_native` 16.1.0 for host projects). Each crate pins its compiler,
so a different version won't be used.

**"value not in range of type" for a frequency or a time.**
The unit literals in `Keel.Units` are exact: `"12 MHz"` is fine, but
`"1.5 us"` fails because `Micro_Seconds` has no fractions. Use a smaller
unit, or check the range of the type. See [Units](../concepts/units.md).

**"violation of restriction No_Implicit_Dynamic_Code".**
On the light runtimes you can't pass `'Access` of a procedure nested in
your main program. Move the procedure (a shell command, an interrupt
handler, a callback) to a library-level package. The
[command shell example](../libraries/cli.md) shows how.

**"ambiguous" names after several `use` clauses.**
Two Keel packages can both have a `Status`, `Byte_Array` or `Field`.
Write the full name, for example `Keel.FS.Byte_Array`, or drop one
`use` clause.

**A unit isn't found (`file "keel-xxx.ads" not found`).**
Check that the crate is in `depends-on`, in `[[pins]]` (with the right
path), and `with`ed in your `.gpr` file. Board packages live in the
board crate: `keel_rp2350` or `keel_stm32g4`.

**A package I need doesn't exist for the NUCLEO.**
Keel 0.7.0 has no STM32 ADC, RTC, PIO or general timer packages. The
book's `_nucleo` projects show how to use those peripherals through
the SVD registers. The [HAL overview](../hal/index.md) has the full
table.

## Flashing

**The `RP2350` drive doesn't appear.**
Hold BOOTSEL while you plug in the USB cable (or while you press reset).
Use a data cable, not a charge-only one.

**`picotool` says no device was found.**
The board must be in BOOTSEL mode, and on Linux you may need a udev
rule for the Raspberry Pi vendor ID (`2e8a`) or to run it with `sudo`.

**OpenOCD can't connect over SWD.**
Check the three wires (SWCLK, SWDIO, GND), that the Debug Probe's
firmware is current, and that you use the Raspberry Pi fork of OpenOCD,
which knows the RP2350. Lower `adapter speed` if the wires are long.

**The program flashes but nothing happens.**
- The Pico 2 W's on-board LED is on the wireless chip, not on a GPIO.
  The examples use an external LED on GP15.
- Check the startup mode in `alire.toml`: with
  `keel_rp2350.Startup = "keel"`, Keel's own startup runs; with
  `"runtime"` the runtime's does. See [Startup](../concepts/boards.md).
- Attach the RTT console and look for a fault report.

## At runtime

**The RTT console shows nothing.**
OpenOCD must find the control block: run `rtt setup` with the RAM range
of your chip (`0x20000000 0x82000` on the RP2350, `0x20000000 0x18000`
on the G474) *after* the program has started, then `rtt start`. See
[Getting started](../getting-started.md#6-see-the-output-the-rtt-console).

**An I2C read returns `No_Device`.**
Run the [I2C scanner](../hal/i2c.md) to see which addresses answer.
Check pull-ups (most breakout boards have them), the address jumper
(BME280 is 16#76# or 16#77#), and that SDA and SCL aren't swapped.

**An I2C read returns `Bus_Stuck`.**
A device is holding SDA low, usually after a reset in the middle of a
transfer. On the RP2350, call `Keel.Bus.I2C.RP2350.Recover`, which clocks
SCL until the device lets go; otherwise power-cycle the sensor.

**The SD card won't mount (`Device_Error` or `Corrupt`).**
Format it FAT32 on a computer and check the CS pin number. `Init`
wakes the card at 400 kHz before speeding up, so the SPI device must be
attached with a `Max_Rate` of 400 kHz, as the
[storage page](../libraries/fs.md) shows. On the NUCLEO there is no SD
support.

**The board resets every few seconds.**
The watchdog is running and nothing feeds it, or the loop is slower
than the timeout. Read the reset reason at start-up to be sure. See
[Watchdog](../hal/watchdog.md).

**A `Timeout` status.**
The peripheral didn't finish in time: often a missing clock (call
`Start_Crystal` first), a wrong pin function, or nothing connected.

## Still stuck?

Open an issue on [GitHub](https://github.com/tradevolta/keel/issues)
with your board, the Keel version, your `alire.toml` and the exact
message.
