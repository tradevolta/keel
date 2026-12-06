# SPI

**What it does.** The fast synchronous bus used by displays, SD cards,
flash chips and CAN controllers. Each device has its own GPIO chip
select, and devices **share a port through an arbiter**: one device
holds the bus at a time (`Acquire` / `Release`), and the port is
reconfigured only when the next device needs other settings. 8-bit
frames go by the CPU, 16-bit streams by DMA.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Bus.SPI.RP2350` | `Keel.Bus.SPI.STM32G4` |
| Ports | `SPI0`, `SPI1` on valid pins | `SPI1`: SCK D13 (PA5), MISO D12 (PA6), MOSI D11 (PA7) |
| Chip select | any GPIO: `Device (SPI0, CS => 17)` | any GPIO: `Device (SPI1, CS_Port => B, CS_Pin => 6)` |
| Rates | from `Peri_Frequency` by even dividers | PCLK2 / 2 .. 256, powers of two |
| Limits | | can't go slow enough for an SD card's 400 kHz start-up at 150 MHz: no SD on the NUCLEO; LD2 shares PA5 with SCK |

## Main calls

| Call | What it does |
|---|---|
| `Open (Port, SCK, TX, RX, Stat)` (RP2350) / `Open (Port, Stat)` (STM32G4) | Take the pins and start the port |
| `Attach (Device, (Mode => 0, Max_Rate => 1_000_000), Stat)` | Register a device and its settings |
| `Acquire (Device, Stat)` / `Release (Device)` | Hold the bus with chip select low |
| `Write (Device, Bytes)`, `Exchange (Device, Bytes)` | Send, or send and receive in place |
| `Start_Stream`, `Finish_Stream` | 16-bit frames by DMA (displays) |
| `Rate_Of (Device)`, `Set_Rate` | The rate the arbiter chose; change it |
| `Device_Signature (...)` | Make the signature drivers take (`Keel.Bus.SPI`) |

Reference: [Keel.Bus.SPI](../reference/keel_core/keel-bus-spi.md),
[Keel.Bus.SPI.RP2350](../reference/keel_rp2350/keel-bus-spi-rp2350.md),
[Keel.Bus.SPI.STM32G4](../reference/keel_stm32g4/keel-bus-spi-stm32g4.md).

## Example: a flash chip's JEDEC id (Pico 2 W)

```ada title="examples/docs_pico2w/src/spi_exchange.adb"
--8<-- "examples/docs_pico2w/src/spi_exchange.adb"
```

## Example: NUCLEO-G474RE

```ada title="examples/docs_nucleo/src/nucleo_spi.adb"
--8<-- "examples/docs_nucleo/src/nucleo_spi.adb"
```

SPI devices with drivers: [ST7789](../drivers/st7789.md),
[MCP2515](../drivers/mcp2515.md), SD cards ([storage](../libraries/fs.md)).
