# PIO

**What it does.** The RP2350's programmable I/O: three blocks of four
small state machines that run tiny programs with exact timing, so the
CPU doesn't have to bit-bang. Keel uses PIO for WS2812 LEDs, 1-Wire,
quadrature encoders and audio. You can write your own programs with
`Keel.PIO.Assembler`, as Ada code.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.PIO.RP2350`, `Keel.PIO.Assembler` | no PIO on the STM32G474 |
| Blocks | 3 (`0 .. 2`), 32 instruction slots each | |
| State machines | 4 per block | |

Ready-made programs in `keel_core`: `Keel.PIO.WS2812_Program`,
`Keel.PIO.OneWire_Program`, `Keel.PIO.Quadrature_Program`,
`Keel.PIO.I2S_Out_Program`, `Keel.PIO.PDM_In_Program`. The chip
packages that use them (`Keel.PIO.RP2350.WS2812`, `Keel.OneWire.RP2350`,
`Keel.Encoder.RP2350`, `Keel.Audio.RP2350`) load them for you.

!!! tip "Who owns what"
    Each block's instruction memory and each state machine has one
    owner. The examples use block 0: machine 0 for 1-Wire or the
    encoder, machine 1 for WS2812. Pick different machines when you
    combine them.

## Main calls

| Call | What it does |
|---|---|
| `Enable (Block)` | Take a block out of reset |
| `Load (Block, Program, Offset, Stat)` | Put a program in free slots; its jumps are relocated |
| `Claim (Block, Machine, Stat)` | Take a state machine |
| `Use_Pin (Block, Pin, Stat)` | Give a GPIO to the block |
| `Configure (Block, Machine, Program, Offset, Config)` | Clock divider, pins, FIFO joins, shifts |
| `Start`, `Stop`, `Restart` | Run the machine |
| `Put`, `Get`, `TX_Full`, `RX_Empty`, ... | FIFOs |
| `Keel.PIO.Assembler`: `Jmp`, `Wait`, `In_From`, `Out_To`, `Push`, `Pull`, `Mov`, `Irq`, `Set`, `Nop` | Build instructions as Ada function calls |

Reference: [Keel.PIO](../reference/keel_core/keel-pio.md),
[Keel.PIO.Assembler](../reference/keel_core/keel-pio-assembler.md),
[Keel.PIO.RP2350](../reference/keel_rp2350/keel-pio-rp2350.md).

## Example: a two-instruction blinker (Pico 2 W)

```ada title="examples/docs_pico2w/src/pio_blink.adb"
--8<-- "examples/docs_pico2w/src/pio_blink.adb"
```
