# I2C

**What it does.** The two-wire bus most sensors use. `Keel.Bus.I2C`
(portable) has addresses, statuses, the bus speeds with their timing
limits, proved clock solvers, the `Controller_Signature` drivers are
written against, and a bus clear that frees a target stuck mid-byte.
`Keel.Bus.I2C.Registers` reads and writes registers and scans the bus.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Bus.I2C.RP2350` | `Keel.Bus.I2C.STM32G4` |
| Controllers | `I2C0`, `I2C1` on valid pin pairs; examples use I2C0 SDA GP4, SCL GP5 | `I2C1`: SDA D14 (PB9), SCL D15 (PB8) |
| Driven by | interrupt, with a deadline | polling |
| Speeds | 10 kHz to 1 MHz (Standard, Fast, Fast-mode Plus) | same |
| Extras | target mode (answer as a register file), `Abandon`, statistics | |
| Tasking | | I2C doesn't work with the tasking runtime |

!!! note "Pull-up resistors"
    I2C needs pull-ups on SDA and SCL. STEMMA QT / Qwiic breakouts have
    them; a bare chip needs about 4.7 kohm to 3.3 V on each line.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Open (Bus, SDA, SCL, Rate, Result)` (RP2350) / `Open (Bus, Rate, Result)` (STM32G4) | chip | Take the pins and set the rate |
| `Write`, `Read`, `Write_Read` | chip | Transfers to a 7-bit address; return a `Keel.Bus.I2C.Status` |
| `Recover` | chip | The nine-clock bus clear |
| `Controller_Signature (Controller, Write, Read, Write_Read)` | `Keel.Bus.I2C` | Make the signature drivers take |
| `Probe`, `Scan (Bus, Seen, Count, Stat)` | `Keel.Bus.I2C.Registers` | Who answers |
| `Read`, `Read_8`, `Read_16`, `Write`, `Write_8`, `Write_16` | `Keel.Bus.I2C.Registers` | Register access |
| `Read_Word`, `Write_Word` | `Keel.Bus.I2C.Registers` | 16-bit registers in the form the INA219 driver takes |

Reference: [Keel.Bus.I2C](../reference/keel_core/keel-bus-i2c.md),
[Keel.Bus.I2C.Registers](../reference/keel_core/keel-bus-i2c-registers.md),
[Keel.Bus.I2C.RP2350](../reference/keel_rp2350/keel-bus-i2c-rp2350.md),
[Keel.Bus.I2C.STM32G4](../reference/keel_stm32g4/keel-bus-i2c-stm32g4.md).

## Example: scan the bus (Pico 2 W)

```ada title="examples/docs_pico2w/src/i2c_scan.adb"
--8<-- "examples/docs_pico2w/src/i2c_scan.adb"
```

## Example: scan and read a BME280 (NUCLEO-G474RE)

The driver code is the same as on the Pico; only the controller and its
`Open` differ.

```ada title="examples/docs_nucleo/src/nucleo_i2c.adb"
--8<-- "examples/docs_nucleo/src/nucleo_i2c.adb"
```

The [drivers](../drivers/index.md) section has one I2C device per page.
