# Getting started

This page takes you from nothing to an example running on a board. It
uses only the tools and commands the Keel repository and the book use.

## 1. Install Alire

Keel builds with [Alire](https://alire.ada.dev/) (`alr`), Ada's package
manager. It downloads the right compilers and runtimes for you. Keel
pins **Alire 2.1.1**. Install it from the
[Alire releases page](https://github.com/alire-project/alire/releases)
and check it:

```sh
alr --version
alr toolchain
```

If you have used Alire before and it can't find a crate or a
toolchain, refresh its index:

```sh
alr update --online
```

You don't install the compilers yourself. Each Keel crate pins them in
its `alire.toml`, and Alire fetches them the first time you build:

| Tool | Version | Used for |
|---|---|---|
| `gnat_arm_elf` | 16.1.0 | Cross compiler for both boards |
| `gnat_native` | 16.1.0 | Host builds: tests and the host examples |
| `gprbuild` | 26.0.1 | The project builder |
| `light_rp2350`, `light_tasking_rp2350` | 16.0.0 | RP2350 runtimes |
| `light_stm32g4xx`, `light_tasking_stm32g4xx` | 16.0.0 | STM32G4 runtimes |
| `gnatprove` | 16.1.0 | Optional: the SPARK proofs |

The cross tools run through Alire, for example:

```sh
alr exec -- arm-eabi-size bin/gpio_blink
```

!!! note "GNATprove is optional"
    You only need `gnatprove` to run the proofs (the `tests/*_proof`
    projects). Alire fetches it for those projects; your applications
    don't need it.

## 2. Get Keel

```sh
git clone https://github.com/tradevolta/keel
cd keel
```

To build exactly what a release contains, check out its tag, for
example `git checkout v0.7.0`.

## 3. Build the examples

The examples on this site live in three crates under `examples/`:

| Crate | Board | Runtime |
|---|---|---|
| `examples/docs_pico2w` | Pico 2 W / Pico 2 | `light_rp2350` |
| `examples/docs_nucleo` | NUCLEO-G474RE | `light_stm32g4xx` |
| `examples/docs_jorvik` | NUCLEO-G474RE, Ada tasks | `light_tasking_stm32g4xx` |
| `examples/docs_host` | Your PC | `gnat_native` |

Each example is its own main program, so one build makes them all:

```sh
cd examples/docs_pico2w
alr build
ls bin/
```

`bin/` now holds one ELF file per example: `gpio_blink`, `i2c_scan`,
`usb_serial` and so on. The first build downloads the toolchain and
takes a few minutes; later builds take seconds.

The host examples run on your PC straight away:

```sh
cd ../docs_host
alr build
./bin/run_all
```

## 4. Flash a Pico 2 W

There are three ways. `tools/flash` in the repository wraps the first
two, for the crate's first executable; for any other example, use the
commands it runs, shown here.

=== "UF2 drag and drop"

    No extra hardware. Convert the ELF to a UF2 file with
    [picotool](https://github.com/raspberrypi/picotool) 2.1.1:

    ```sh
    picotool uf2 convert bin/gpio_blink -t elf bin/gpio_blink.uf2
    ```

    Hold the **BOOTSEL** button, plug the board into USB, and copy
    `bin/gpio_blink.uf2` to the `RP2350` drive that appears. The board
    reboots into your program.

=== "picotool over USB"

    With the board in BOOTSEL mode:

    ```sh
    picotool uf2 convert bin/gpio_blink -t elf bin/gpio_blink.uf2
    picotool load -x bin/gpio_blink.uf2
    ```

=== "SWD with a Debug Probe"

    With a Raspberry Pi Debug Probe (CMSIS-DAP) on the SWD pins and the
    Raspberry Pi fork of OpenOCD (it has `target/rp2350.cfg`):

    ```sh
    openocd -f interface/cmsis-dap.cfg -f target/rp2350.cfg \
      -c "adapter speed 5000" \
      -c "program bin/gpio_blink verify reset exit"
    ```

    This is what `tools/flash swd <crate-dir>` runs.

## 5. Flash a NUCLEO-G474RE

The NUCLEO has an ST-LINK on board: plug in its USB cable. Flash the
ELF with OpenOCD:

```sh
openocd -f interface/stlink.cfg -f target/stm32g4x.cfg \
  -c "program bin/nucleo_blink verify reset exit"
```

!!! note
    The book's NUCLEO projects flash "the ELF" without a helper script;
    this OpenOCD line is the usual command for an ST-LINK board, not one
    quoted from the book. STMicroelectronics'
    [STM32CubeProgrammer](https://www.st.com/en/development-tools/stm32cubeprog.html)
    works too.

## 6. See the output: the RTT console

Most examples print with `Keel.Trace`, which writes to an RTT buffer in
RAM (SEGGER's Real-Time Transfer). A debug probe reads it, so you need
no UART and no extra pins. Start OpenOCD with an RTT server, as the
book's Chapter 5 does:

```sh
openocd -f interface/cmsis-dap.cfg -f target/rp2350.cfg \
  -c "adapter speed 5000" \
  -c "rtt setup 0x20000000 0x82000 {SEGGER RTT}" \
  -c "rtt server start 9090 0"
```

Then:

1. Connect to OpenOCD's command port: `telnet localhost 4444`.
2. Type `reset run`, then `rtt start`.
3. Connect any TCP client to port 9090 to see the text, for example
   `nc localhost 9090`.

On the NUCLEO, use `interface/stlink.cfg -f target/stm32g4x.cfg` and
the STM32G474's 96 KB of SRAM as the search range:
`rtt setup 0x20000000 0x18000 {SEGGER RTT}`.

Some examples talk over a serial port instead: the
[UART](hal/uart.md) examples (the Debug Probe's UART on the Pico, the
ST-LINK's virtual COM port on the NUCLEO), the [USB serial](hal/usb.md)
example and the [command shell](libraries/cli.md). Open those with any
terminal at 115 200 baud.

## 7. Run the host tests (optional)

The repository's own checks are under `tests/`. Each `*_host` crate runs
on your PC; each `*_proof` crate runs GNATprove. `tools/ci-build`
builds and runs everything as CI does:

```sh
tools/ci-build                         # everything (slow)
tools/ci-build tests/gpio_host         # one crate
tools/ci-build examples/docs_host      # build and run the host examples
```

## Next

- [Concepts](concepts/index.md) explains what you just built.
- [GPIO](hal/gpio.md) is a good first component page.
- [Your own application crate](recipes/new-crate.md) starts a project
  of your own that uses Keel.
