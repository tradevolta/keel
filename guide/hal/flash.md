# Flash

**What it does.** Erases, programs and reads a region of the chip's own
flash that your program doesn't occupy, for settings and logs that
survive a reset and a reflash. A region provides
`Keel.Flash.Region_Signature`, which the
[key-value store](../libraries/fs.md) takes.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Flash.RP2350` | `Keel.Flash.STM32G4` |
| Medium | 4 MB QSPI flash, 4 KB sectors (1 024 of them) | bank 2 of the 512 KB flash, 2 KB pages (128 in bank 2) |
| How | through the boot ROM, with XIP off: interrupts masked meanwhile, core 1 and the DMA must keep off flash | from bank 1 while bank 2 is written: nothing stops |
| Region | `Region (First => Sector, Count => N)` | `Region (First => Page, Count => N)`; needs dual-bank mode (`Dual_Bank`), the factory setting |
| Checks | `Usable`: not overlapping the program (`Image_End`), not past the end | same |

## Main calls

| Call | What it does |
|---|---|
| `package R is new Region (First, Count)` | A region of sectors/pages |
| `R.Erase`, `R.Program`, `R.Read` | Erase a sector, program bytes, read bytes |
| `R.Signature` | The region as a `Keel.Flash.Region_Signature` |
| `Usable`, `Image_End` | Is the region clear of the program |

Reference: [Keel.Flash](../reference/keel_core/keel-flash.md),
[Keel.Flash.RP2350](../reference/keel_rp2350/keel-flash-rp2350.md),
[Keel.Flash.STM32G4](../reference/keel_stm32g4/keel-flash-stm32g4.md).

## Examples

Both boards' examples store settings with `Keel.FS.KV` on a flash
region; see [Storage](../libraries/fs.md#the-key-value-store).
