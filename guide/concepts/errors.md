# Errors, contracts and SPARK

## No exceptions: status results

HAL code raises no exceptions. A call that can fail has a
`Stat : out Status` (or `Result`) parameter, and you check it:

```ada
Keel.GPIO.RP2350.Claim (LED, (others => <>), Stat);
if Stat /= Keel.Ok then
   Keel.Trace.Put_Line ("LED pin: " & Stat'Image);
end if;
```

`Keel.Status` has four values:

| Value | Meaning |
|---|---|
| `Ok` | It worked |
| `In_Use` | The resource (pin, channel, state machine, bus) already has an owner |
| `Not_Supported` | This chip can't do what you asked: a baud rate no divider makes, a pull-down on an RP2350 A2 pin, a rate out of range |
| `Timeout` | The hardware didn't report ready in time: a crystal that didn't start, a PLL that didn't lock |

Buses and storage add their own, more specific types:

| Type | Package | Values (examples) |
|---|---|---|
| `Keel.Bus.I2C.Status` | I2C | `Ok`, `No_Device`, `Refused`, `Lost_Arbitration`, `Bus_Stuck`, `Timeout` |
| `Keel.Bus.CAN.Status` | CAN | `Ok`, `Full`, `Off_Bus`, `No_Controller` |
| `Keel.OneWire.Status` | 1-Wire | `Ok`, `No_Device`, `CRC_Error`, `Bus_Low`, `Timeout` |
| `Keel.FS.Result` | Storage | `Ok`, `Not_Found`, `Full`, `Corrupt`, `Device_Error`, `Unsupported`, `Bad_Name` |
| `Keel.Drivers.Reading_Status` | Drivers | `Ok`, `No_Device`, `Not_Ready`, `Bus_Error`, `Wrong_Chip`, `Bad_CRC`, `Out_Of_Range` |

Printing `Stat'Image` is the quickest way to see what went wrong.

!!! tip "use type"
    To compare a status with `=` or `/=` you need its operators
    visible: `with Keel; use type Keel.Status;`. The examples do this.

## Contracts: Pre and Post

Most HAL calls state what they need and what they promise as Ada
contracts. For example, from `Keel.GPIO.RP2350`:

```ada
procedure Set (P : in out Output_Pin; To : Level)
  with Pre  => Is_Claimed (P),
       Post => Driven (P) = To;
```

Calling `Set` on a pin you never claimed breaks the precondition. With
assertions on (`-gnata`, or Alire's development profile, which the
examples build with), that stops at the call with a clear message,
instead of quietly writing to a register. The contracts are also the
best documentation: the [reference pages](../reference/index.md) show
them.

## Ownership

Every pin, DMA channel, PIO state machine, timer and bus has one owner:

- Pin and peripheral objects are `limited`: they can't be copied.
- `Claim` / `Open` returns `In_Use` if another object owns the resource.
- `Release` gives it back.

So declare each pin once, in one place (often a package of your own
called `Board`), and pass it by reference.

## SPARK and proofs

Much of `keel_core` is written in SPARK, the provable subset of Ada, and
proved with GNATprove. The level differs by package, and each spec says
so in its aspects and comments:

- **Silver (absence of run-time errors):** no overflow, no range or
  index error can happen. Most of `keel_core`'s logic: units, the clock,
  PWM, UART, I2C and SPI solvers, ADC scaling, the CAN model, NMEA, PID,
  filters, encoders, the log line, the shell's line discipline.
- **Gold (functional properties):** the code is proved to do what its
  contract says, for example `Keel.Ring_Buffers` (a lock-free ring proved
  at Gold), `Keel.NMEA.Checksum` against its definition, the SHT4x CRC.
- **Not in SPARK:** the chip HALs, which touch registers, are ordinary
  Ada checked by their contracts at run time and by the hardware tests.

The proofs run in CI (`tests/*_proof`); [Proof status](proof.md) has the
counts. You don't need GNATprove to use
Keel. If you want to prove your own code, write it in SPARK and call
Keel's SPARK packages: their contracts are what the prover works with.
