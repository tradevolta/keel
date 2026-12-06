# DMA

**What it does.** Moves data between memory and peripherals without the
CPU. Keel makes this safe with **lent buffers**: a `Keel.DMA.Buffers`
buffer is lent to a transfer as a `Region`, and the program gets it
back only with the `Receipt` the driver hands over when the transfer is
done. So the program can't read a buffer the DMA is still writing.
`Keel.DMA.Ping_Pong` handles double buffering with one channel.

Most programs use DMA indirectly: the SPI streams, the UART's DMA
receive, ADC streaming, audio and the ST7789 driver do it for you.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.DMA.RP2350` | `Keel.DMA.STM32G4` |
| Channels | 16 (0-15) | DMA1, 8 |
| Pacing | a peripheral's DREQ, or as fast as possible | DMAMUX request, or memory to memory |
| Rings | power-of-two sizes | circular mode, any length |
| Interrupt | DMA_IRQ_0 for all channels (Keel's handler) | one per channel |

## Main calls

| Call | What it does |
|---|---|
| `Enable`, `Claim (Channel, Stat)` | Start the DMA block; take a channel |
| `Lend (Buffer, Region)` | Hand a buffer to the DMA |
| `Start (Channel, Transfer, Stat)` | Start a transfer: `From`, `To`, `Size`, `Count` |
| `Wait (Channel, Receipt)` | Sleep until it's done; a version with a deadline exists |
| `Reclaim (Buffer, Receipt)` | Take the buffer back |
| `Stop (Channel, Receipt)` | Abort and take the receipt |
| `Moved (Receipt)` | How many elements moved |
| `Put`, `Get`, `Fill` | Use a buffer you hold |

Reference: [Keel.DMA](../reference/keel_core/keel-dma.md),
[Keel.DMA.Buffers](../reference/keel_core/keel-dma-buffers.md),
[Keel.DMA.Ping_Pong](../reference/keel_core/keel-dma-ping_pong.md),
[Keel.DMA.RP2350](../reference/keel_rp2350/keel-dma-rp2350.md),
[Keel.DMA.STM32G4](../reference/keel_stm32g4/keel-dma-stm32g4.md).

## Example: memory to memory (Pico 2 W)

```ada title="examples/docs_pico2w/src/dma_copy.adb"
--8<-- "examples/docs_pico2w/src/dma_copy.adb"
```

On the NUCLEO, see the book's `book/ch12_dma_bench_nucleo` project.
