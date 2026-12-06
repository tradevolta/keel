# SHT4x: temperature and humidity

**What it does.** Sensirion's SHT40, SHT41 and SHT45. A measurement is a command, a wait of up to 8.3 ms and a six-byte read; every reply is checked against its CRC (the CRC is proved against its definition). The driver splits the measurement in two so your program does the waiting.

| | |
|---|---|
| Package | `Keel.Drivers.SHT4x` |
| Connects through | I2C, address 16#44# |
| Boards | Any board with the bus: the driver names no chip. Example on the Pico 2 W. |

## Setting it up

A driver is a generic: instantiate it with your bus's signature.

```ada
package SHT is new Keel.Drivers.SHT4x (Port);   --  Port: an I2C Controller_Signature
```

## Main calls

| Call | What it does |
|---|---|
| `Start (Sensor, Bus, Stat)` | Send the measure command |
| `Measure_Time` | How long to wait, in microseconds |
| `Collect (Sensor, Bus, T, RH, Stat)` | Read six bytes, check both CRCs; hundredths of a degree and of a percent |
| `Serial_Number` | Read the part's serial number |

Reference: [keel-drivers-sht4x](../reference/keel_drivers/keel-drivers-sht4x.md).

## Example

```ada title="examples/docs_pico2w/src/sht4x_read.adb"
--8<-- "examples/docs_pico2w/src/sht4x_read.adb"
```
