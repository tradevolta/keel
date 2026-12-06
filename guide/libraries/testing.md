# Testing on the host (keel_host)

**What it does.** Lets you run your application logic and drivers on
your PC, with no board. `keel_host` has fakes with the same API as the
chip packages:

| Fake | Stands in for | Test hooks |
|---|---|---|
| `Keel.GPIO.Fake` | `Keel.GPIO.RP2350` | `Press`, `Let_Go` (drive an input), `Lamp`, `Edges` (read an output), `Refuse_Pull_Down` |
| `Keel.Bus.I2C.Fake` | an I2C controller and its devices | `Attach_Registers`, `Attach_Model`, `Poke`, `Peek`, a transfer log, `Hold_SDA` |
| `Keel.Bus.SPI.Fake` | an SPI bus | listeners for device models, frame and bit counts |
| `Keel.OneWire.Fake` | a 1-Wire bus | simulated DS18B20s |
| `Keel.DMA.Fake` | a DMA channel | |

Host crates use `gnat_native` instead of `gnat_arm_elf`, and build with
`-gnata` so every contract is checked: a test that breaks a
precondition fails at the call.

## How to make your code testable

Write the logic as a **generic over a signature** (or over the driver),
not against a chip package. Then instantiate it with the chip package in
the firmware and with the fake in the test. The examples below do this
with a small `Lamp_Logic` package.

## Example: application logic against a fake pin

```ada title="examples/docs_host/src/lamp_logic.ads"
--8<-- "examples/docs_host/src/lamp_logic.ads"
```

```ada title="examples/docs_host/src/lamp_logic.adb"
--8<-- "examples/docs_host/src/lamp_logic.adb"
```

```ada title="examples/docs_host/src/host_fake_gpio.adb"
--8<-- "examples/docs_host/src/host_fake_gpio.adb"
```

## Example: a sensor driver against a fake bus

```ada title="examples/docs_host/src/host_fake_i2c.adb"
--8<-- "examples/docs_host/src/host_fake_i2c.adb"
```

## The host crate

```toml title="examples/docs_host/alire.toml"
--8<-- "examples/docs_host/alire.toml"
```

Run everything with `alr build && ./bin/run_all` in
`examples/docs_host`. CI runs it on every push. The repository's own
tests under `tests/*_host` are larger examples of the same approach.

Reference: [keel_host packages](../reference/index.md#keel_host).
