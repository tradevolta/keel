# keel_boards

Board descriptions for the two boards of the book, Volume 3,
Chapter 1: `Keel.Boards.Pico_2_W` and `Keel.Boards.Nucleo_G474RE`.

Each board package names the pins the book wires on that board (the
LED, the console UART, the I2C and SPI pins, and on the Pico 2 W the
CYW43439 connections), and has Boolean capability constants:
`Has_PIO`, `Has_WiFi`, `Has_BLE` and `GPIO_Count`.

`ld/<board>/memory.toml` is the board's memory map, and
`tools/memgen` turns it into `memory.ld`. The crate publishes the
linker switches `Pico_2_W_Linker_Switches` and
`Nucleo_G474RE_Linker_Switches`; a project puts them before the chip
crate's linker switches, so `INCLUDE memory.ld` finds the board's
script.

`checks/` holds one package per board and feature, such as
`Keel.Boards.Nucleo_G474RE.WiFi`. A program that needs the feature
says `with` of it; if the board lacks the feature, the build stops
with a message that names the board and the feature. These packages
are not part of the library: a project adds `checks/` to its source
directories.

The crate is additive: it changes no existing Keel package.
