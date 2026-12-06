# 24LC EEPROMs

**What it does.** Microchip's 24LC32A and similar I2C EEPROMs with a two-byte address (24LC32A to 24LC512). Writes are split at page edges, and the driver waits out each write cycle (up to 5 ms) by polling for an ACK.

| | |
|---|---|
| Package | `Keel.Drivers.EEPROM_24LC` |
| Connects through | I2C, address 16#50# to 16#57# |
| Boards | Any board with the bus: the driver names no chip. Example on the Pico 2 W. |

## Setting it up

A driver is a generic: instantiate it with your bus's signature.

```ada
package Timer is new Keel.Time.Clock_Signature
  (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
package EEPROM is new Keel.Drivers.EEPROM_24LC
  (Port, Timer, Size => 4_096, Page => 32);   --  a 24LC32A
```

## Main calls

| Call | What it does |
|---|---|
| `Write (Bus, Offset, Data, Stat)` | Write any length, a page at a time, polling out each write cycle |
| `Read (Bus, Offset, Data, Stat)` | Read any length |
| `Default_Address`, `Write_Cycle` | 16#50#; 5 ms |

Reference: [keel-drivers-eeprom_24lc](../reference/keel_drivers/keel-drivers-eeprom_24lc.md).

## Example

```ada title="examples/docs_pico2w/src/eeprom_24lc.adb"
--8<-- "examples/docs_pico2w/src/eeprom_24lc.adb"
```
