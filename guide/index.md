# Keel

Keel is a hardware abstraction layer (HAL) and driver set for
microcontrollers, written in Ada 2022 with SPARK proofs. You use it to
write firmware for small boards: blink LEDs, read sensors, drive
displays and motors, log to an SD card, talk CAN or USB. The same
application code runs on more than one chip.

This site shows you how to **use Keel in your own applications**. Each
HAL component, driver and library has a page with what it does, which
boards it works on, its main calls and a complete example program you
can copy. Every example on this site is built by CI, so the code you
copy compiles.

## What Keel gives you

- **A layered design.** Your application talks to portable packages in
  `keel_core` (`Keel.GPIO`, `Keel.Bus.I2C`, `Keel.PWM` and so on).
  A chip HAL (`keel_rp2350` or `keel_stm32g4`) drives the hardware.
  Device drivers (`keel_drivers`) are written against small
  *signatures*, so a BME280 driver works on any I2C controller, and
  even on a fake one in a test on your PC. See
  [Crates and layers](concepts/crates.md).
- **Seams for time and synchronisation.** The same code runs on bare
  metal (`Keel.Time.Bare`, `Keel.Sync.Bare`) or on Ada tasks with the
  Jorvik profile (`keel_seam_jorvik`). See [The seams](concepts/seams.md).
- **No exceptions in the HAL.** Calls report a status (`Keel.Status`
  and a few bus-specific ones) and state what they need in contracts
  (`Pre`/`Post`). Many core packages are proved with GNATprove. See
  [Errors, contracts and SPARK](concepts/errors.md).
- **Units in the code.** Frequencies and durations can be written as
  `"1 kHz"` or `"500 ms"`. See [Units and time](concepts/units.md).

## Boards

| Board | Chip | Role |
|---|---|---|
| Raspberry Pi Pico 2 W (and Pico 2) | RP2350, Cortex-M33 | Primary board: every component |
| ST NUCLEO-G474RE | STM32G474RE, Cortex-M4 | Secondary board: most components |
| Your PC | (host) | Portable logic and fakes, for tests |

The [HAL overview](hal/index.md) has a table of which component works
on which board.

## Status

Keel is **pre-1.0**. The latest tag is **`v0.8.0`** (Volume 2,
Chapter 9). `main` also has Volume 3 work (`keel_boards` and the
networking stack). Networking examples are built by CI and have not
yet been run on hardware. APIs can still change between minor
versions; pin the exact version or commit you build against (see
[Your own application crate](recipes/new-crate.md)).
Keel is not published in the Alire community index yet, so you use it
from a clone of the repository.

The 1.0 plan (API freeze at Volume 3, Chapter 6) is
[`docs/roadmap-1.0.md`](https://github.com/tradevolta/keel/blob/main/docs/roadmap-1.0.md).
Bench runs for that plan are
[`docs/bench/keel-1.0-bench-checklist.md`](https://github.com/tradevolta/keel/blob/main/docs/bench/keel-1.0-bench-checklist.md).

## Licence

Keel is licensed under the **Apache License 2.0**. See
[`LICENSE`](https://github.com/tradevolta/keel/blob/main/LICENSE) and
[`LICENSING.md`](https://github.com/tradevolta/keel/blob/main/LICENSING.md)
for the third-party parts (runtimes, firmware) you combine it with.

## Where to start

1. [Getting started](getting-started.md): install the tools, build an
   example, flash it, see its output.
2. [Concepts](concepts/index.md): how a Keel program is put together.
3. Pick the components you need from [HAL](hal/index.md),
   [Drivers](drivers/index.md) and [Libraries](libraries/index.md).
4. [Your own application crate](recipes/new-crate.md): start a project
   of your own.

Keel is built chapter by chapter in the book *Bare Metal to Cloud with
Ada* by Vincent Donkor. The book explains how and why each part works;
this site is the short practical guide. See [The book](recipes/book.md).
