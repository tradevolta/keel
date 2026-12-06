# Crates and layers

Keel is a set of [Alire](https://alire.ada.dev/) crates in one
repository, under `crates/`. Your program depends on the ones it uses.

## The crates

| Crate | What it holds | You need it when |
|---|---|---|
| `keel_core` | The portable layer: status, units, the signatures, and every piece of logic that doesn't touch a chip (clock solvers, PID, filters, ring buffers, NMEA, the CAN and I2C models, `Keel.Trace`) | Always |
| `keel_rp2350` | The RP2350 chip HAL, its startup code and linker script | Your board is a Pico 2 / Pico 2 W |
| `keel_rp2350_svd` | The RP2350's registers, generated from its SVD file | With `keel_rp2350` (it depends on it) |
| `keel_stm32g4` | The STM32G474 chip HAL, its startup code and linker script | Your board is the NUCLEO-G474RE |
| `keel_stm32g4_svd` | The STM32G474's registers | With `keel_stm32g4` |
| `keel_drivers` | Device drivers: BME280, SHT4x, VEML7700, INA219, DS18B20, WS2812, SSD1306, ST7789, MCP2515, 24LC EEPROMs, TB6612FNG | You use one of those devices |
| `keel_fs` | Storage: SD cards over SPI, FAT16/FAT32, a power-safe key-value store on flash | You store data |
| `keel_cli` | A command shell over any console | You want commands over serial |
| `keel_log` | Log lines with a level and a time stamp | You want a log |
| `keel_ui` | 2D graphics for colour displays: canvas, font, widgets | You draw on a TFT |
| `keel_seam_jorvik` | The seams on Ada tasks (Jorvik profile) | You use Ada tasking |
| `keel_host` | Fakes of GPIO, I2C, SPI, 1-Wire and DMA, for tests on a PC | You test without a board |
| `keel_adl_compat` | Adapters to the Ada Drivers Library's `hal` interfaces | You reuse an ADL driver crate |

## The layers

The book numbers the layers from the metal up:

| Layer | What | Where |
|---|---|---|
| L0 | Startup: vector table, reset handler, linker script | `keel_rp2350`, `keel_stm32g4` (`Startup = "keel"`) |
| L1 | Registers, generated from the SVD files | `keel_rp2350_svd`, `keel_stm32g4_svd` |
| L2 | The chip HAL: `Keel.GPIO.RP2350`, `Keel.Bus.I2C.STM32G4`, ... | `keel_rp2350`, `keel_stm32g4` |
| L3 | Portable interfaces: types, signatures, proved logic | `keel_core` |
| Drivers and middleware | Devices, storage, shell, log, graphics | `keel_drivers`, `keel_fs`, `keel_cli`, `keel_log`, `keel_ui` |

Your application sits on top. It uses L2 to set up the hardware it
needs and L3 types to talk about it. Drivers and middleware only ever
see L3.

## Package names follow the hardware

The portable package for a component is `Keel.<Component>`; its chip
package is a child named after the chip:

```text
Keel.GPIO                 portable: Level, Pull, Output_Config, the signatures
Keel.GPIO.RP2350          the RP2350's pins
Keel.GPIO.STM32G4         the STM32G474's pins
Keel.Bus.I2C              portable: addresses, statuses, Controller_Signature
Keel.Bus.I2C.RP2350       the RP2350's two I2C controllers
Keel.Bus.I2C.STM32G4      the STM32G474's I2C1
```

So moving a program from one board to the other mostly means changing
the `with` clauses of the chip packages and the pins.

## Signatures: how drivers stay portable

A driver doesn't name a chip. It is a *generic* that takes a
**signature**: a small generic package that lists the operations the
driver needs. For example, `Keel.Bus.I2C.Controller_Signature` is a bus
type with `Write`, `Read` and `Write_Read`. You make one from your chip's
controller and give it to the driver:

```ada
package Port is new Keel.Bus.I2C.Controller_Signature
  (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
   Keel.Bus.I2C.RP2350.Write_Read);
package BME is new Keel.Drivers.BME280.I2C (Port);
```

Many chip packages already provide the instance, often called `Fits` or
`Signature` (for example `Keel.Bus.UART.RP2350.Console (UART0).Fits`).
On the host, `Keel.Bus.I2C.Fake.Signature` is the same thing for the
fake bus, so the same driver runs in a test.

The main signatures:

| Signature | Package | Made from |
|---|---|---|
| `Output_Signature`, `Input_Signature` | `Keel.GPIO` | A pin type and `Set` / `Get` |
| `Clock_Signature` | `Keel.Time` | `Clock` and `Wait_Until` |
| `Event_Signature`, `Deadline_Signature` | `Keel.Sync` | An event type, `Signal`, `Wait` |
| `Controller_Signature` | `Keel.Bus.I2C` | A controller and its transfers |
| `Device_Signature` | `Keel.Bus.SPI` | A device and `Acquire`, `Exchange`, ... |
| `Text_Signature` | `Keel.Bus.UART` | A console's `Write` and `Read` |
| `Bus_Signature` | `Keel.OneWire` | `Reset` and `Touch` |
| `Strip_Signature` | `Keel.Drivers.WS2812` | A transport's `Put` |
| `Controller_Signature` | `Keel.USB` | A USB device controller |
| `Region_Signature` | `Keel.Flash` | A flash region's erase, program, read |

The [API reference](../reference/index.md) has every one, exactly.

## Ownership

Pins and peripherals have one owner. A pin object is `limited`, so it
can't be copied, and `Claim` refuses a pin another object already owns
with `In_Use`. The same goes for DMA channels, PIO state machines,
timers and buses. This catches two drivers fighting over a pin at the
first call, not with a scope. See [Errors, contracts and
SPARK](errors.md).
