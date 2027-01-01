# Keel

Keel is an Apache-2.0 Ada 2022 / SPARK hardware abstraction layer and
driver set for microcontrollers, built chapter by chapter in the book
*Bare Metal to Cloud with Ada: Building a Verified HAL, Drivers and IoT
Devices on the Raspberry Pi Pico 2 W* (Vincent Donkor).

Primary board: Raspberry Pi Pico 2 W (RP2350). Secondary board:
ST NUCLEO-G474RE (STM32G474).

**Status: pre-1.0.** The latest tag is `v0.8.0` (Volume 2, Chapter 9).
`main` also has Volume 3 work: `keel_boards` (Chapter 1) and the
networking stack (W5500, CYW43 Wi-Fi, lwIP, TLS, MQTT, CoAP, OTA
checking). Networking examples are built by CI and have not yet been
run on hardware. APIs can still change before 1.0. The 1.0 plan is
[docs/roadmap-1.0.md](docs/roadmap-1.0.md); bench runs are
[docs/bench/keel-1.0-bench-checklist.md](docs/bench/keel-1.0-bench-checklist.md).

**Guide: <https://tradevolta.github.io/keel/>**: how to build
applications with Keel, with a compile-checked example for every HAL
component, driver and library (sources in `guide/` and `examples/`).

## Layout

| Path | What lives there |
|---|---|
| `crates/` | The Keel Alire crates: `keel_core`, the boards (`keel_rp2350`, `keel_stm32g4`), drivers and libraries |
| `examples/` | The guide's example programs, one crate per board (built by CI; the host ones run) |
| `guide/` | The guide's pages (MkDocs Material, `mkdocs.yml`), published to GitHub Pages |
| `book/` | One Alire crate per chapter project (`chNN_<slug>`), plus `book/listings/` exported from the manuscript |
| `tools/` | Host tools: `flash` (UF2/BOOTSEL/SWD), `ci-build`, `memgen` (`memory.toml` to linker script), `docs-reference` (the guide's API pages) |
| `tests/` | Host tests (`trace_host` from Chapter 5), HIL scenarios and proof projects (from Chapter 24) |
| `docs/` | Documentation, the 1.0 roadmap (`docs/roadmap-1.0.md`), the 1.0 bench checklist (`docs/bench/`), architecture decision records (`docs/adr/`) and design notes (`docs/design/`) |
| `alire/` | Index fragments and release scripts (from Keel 0.1.0) |
| `.github/workflows/` | CI: builds every crate on each push and weekly |

Each crate has its own `alire.toml` and pins exact versions, so a
chapter tag always rebuilds the way the printed book shows it.

## Toolchain (pinned)

| Tool | Version |
|---|---|
| Alire (`alr`) | 2.1.1 |
| `gnat_arm_elf` | 16.1.0 |
| `gnat_native` | 16.1.0 (host builds) |
| `gprbuild` | 26.0.1 |
| `light_tasking_rp2350`, `light_rp2350` | 16.0.0 (community bb-runtimes) |
| picotool | 2.1.1 |
| OpenOCD | Raspberry Pi fork (`sdk-2.0.0`), needs `target/rp2350.cfg` |

## Quick start

```
git clone https://github.com/tradevolta/keel
cd keel/book/ch01_hello_photon
alr build
cd ../..
tools/flash uf2 book/ch01_hello_photon
```

Then hold BOOTSEL, plug in the Pico 2 W and copy
`book/ch01_hello_photon/bin/hello_photon.uf2` to the `RP2350` drive.

## Licence

Keel is licensed under the Apache License, Version 2.0; see `LICENSE`
in the upstream repository and `LICENSING.md` for the third-party
components (runtimes, firmware) you combine it with.
