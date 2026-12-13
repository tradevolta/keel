# keel_device_bme280 (experimental)

Bosch's BME280 on any `Keel.Device.I2C_Bus` device, after
nanoFramework's `Iot.Device.Bmxx80`. `Keel.Device.BME280` holds
what needs no bus (Sampling, Power_Mode, Filtering_Mode,
Standby_Time, register values, measurement time, units) and is
proved with SPARK; `Keel.Device.BME280.I2C` is the sensor.

The compensation is `Keel.Drivers.BME280`'s: the datasheet's
integer formulas (BST-BME280-DS001-24, revision 1.24, section
4.2.3), proved free of overflow, and checked in
`tests/device_host` against the datasheet's own C code compiled
with GCC. See `crates/keel_device/README.md` for the
nanoFramework mapping.
