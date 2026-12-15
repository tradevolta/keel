# keel_device_sht4x (experimental)

Sensirion's SHT40, SHT41 and SHT45 humidity and temperature sensors
on any `Keel.Device.I2C_Bus` device, after nanoFramework's
`Iot.Device.Sht4x`. `Keel.Device.SHT4x` holds what needs no bus (the
two addresses, the measurement and reset times, `Reading` in
hundredths of a degree and of a percent) and is proved with SPARK.
`Keel.Device.SHT4x.I2C` is the sensor: `Open` (reads the serial
number, so the chip and its CRC are checked), `Is_Open`,
`Serial_Number_Of`, `Start_Measurement`, `Is_Measuring`,
`Read_Measurement`, `Reset` and `Last_Error`.

Nothing that talks to the chip is new: the binding instantiates
`Keel.Drivers.SHT4x` (its CRC-8 proved against Sensirion's
definition) over the handle through
`Keel.Device.I2C_Bus.Controller_View`.

The sensor refuses its address while it measures and doesn't stretch
the clock, so a measurement is `Start_Measurement`, a wait of
`Measurement_Time` (8.3 ms) and `Read_Measurement`, which says
`Not_Ready` if it comes too soon.

Source: the SHT4x datasheet, version 7.3 (the one
`Keel.Drivers.SHT4x` cites): commands 0xFD (high repeatability),
0x89 (serial number), 0x94 (soft reset), the conversion formulas and
the address 0x44 (0x45 for the SHT40-BD1B).

Not yet: the medium and low repeatability commands and the heater
(nanoFramework's `ReadData` takes a precision and a heater setting).
