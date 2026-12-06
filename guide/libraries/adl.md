# Ada Drivers Library (keel_adl_compat)

**What it does.** Adapts Keel's buses to the interfaces of the Ada
Drivers Library's `hal` crate (`hal` 0.3), so community driver crates
written for it, such as the `bme280` crate in the Alire index, run on
Keel next to Keel's own drivers.

`Keel.ADL_Compat.I2C` turns any Keel I2C controller (anything with
`Keel.Bus.I2C.Controller_Signature`) into a `HAL.I2C.I2C_Port`.

Two conventions differ:

- **Addresses.** `HAL.I2C` addresses are the 7-bit address shifted left
  (as in the first byte on the wire), so ADL drivers pass
  `2 * 16#76#`. Keel's are the 7-bit address itself.
- **Timeouts.** HAL's `Timeout` (milliseconds) is ignored: a Keel
  controller has its own and reports it as a status.

## Setting it up

```toml
[[depends-on]]
keel_adl_compat = "*"   # brings in hal ~0.3.0
```

```ada
package Adapter is new Keel.ADL_Compat.I2C (Port);   --  Port: your I2C signature
Bus    : aliased Controller (I2C0);
HAL_Port : Adapter.Port (Bus'Access);                --  a HAL.I2C.I2C_Port
```

Reference: [Keel.ADL_Compat](../reference/keel_adl_compat/keel-adl_compat.md),
[Keel.ADL_Compat.I2C](../reference/keel_adl_compat/keel-adl_compat-i2c.md).

## Example: on your PC

The host fake stands in for a real controller here; on a board, give
the adapter your chip's I2C controller instead.

```ada title="examples/docs_host/src/host_adl.adb"
--8<-- "examples/docs_host/src/host_adl.adb"
```

The repository's `tests/i2c_host` runs Max Reznik's `bme280` crate
through this adapter and compares it with Keel's own BME280 driver.
