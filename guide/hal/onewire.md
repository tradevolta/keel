# 1-Wire

**What it does.** Dallas/Maxim's one-wire bus, for DS18B20 temperature
probes and other devices that share one data line. `Keel.OneWire`
(portable) has the proved CRC-8, the bus signature, `Protocol` with the
ROM search, and `Bit_Bang` for chips without PIO.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.OneWire.RP2350`, on a PIO state machine | `Keel.OneWire.Bit_Bang` over an open-drain pin (`Claim_Open_Drain`, `Sense`) |
| Timing | exact, by the state machine; interrupts can't stretch it | by the CPU with interrupts masked for each slot |
| Pull-up | 4.7 kohm to 3.3 V | 4.7 kohm to 3.3 V |

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Open (Bus, Sys_Hz, Stat)` | `Keel.OneWire.RP2350` | Load the program and start the machine |
| `Reset`, `Touch` | chip | The two primitives of `Bus_Signature` |
| `Bus_Signature (Bus, Reset, Touch)` | `Keel.OneWire` | Make the signature |
| `Protocol.Next (Bus, Search, ROM, More, Stat)` | `Keel.OneWire.Protocol` | ROM search, one device per call |
| `Family (ROM)`, `CRC8` | `Keel.OneWire` | A device's family code; the checksum |

Reference: [Keel.OneWire](../reference/keel_core/keel-onewire.md),
[Keel.OneWire.Protocol](../reference/keel_core/keel-onewire-protocol.md),
[Keel.OneWire.Bit_Bang](../reference/keel_core/keel-onewire-bit_bang.md),
[Keel.OneWire.RP2350](../reference/keel_rp2350/keel-onewire-rp2350.md).

## Example

The [DS18B20 page](../drivers/ds18b20.md) has the complete program: it
opens the bus on GP22, searches it and reads every probe. On the NUCLEO,
the book's `book/ch13_thermo_nucleo` project uses `Bit_Bang`.
