# keel_device_veml7700 (experimental)

Vishay's VEML7700 ambient light sensor on any `Keel.Device.I2C_Bus`
device. nanoFramework has no VEML7700 binding; this follows the
shape of its other bindings. `Keel.Device.VEML7700` holds the address
(0x10) and `Reading` (milli-lux and the raw count); the settings,
the search for a gain and integration time that suit the light and
the lux arithmetic, with the correction above 1000 lx, are
`Keel.Drivers.VEML7700`'s and are proved there.
`Keel.Device.VEML7700.I2C` is the sensor: `Open` (checks the id,
0x81, and powers on), `Is_Open`, `Read_Step`, `Wait_Time`,
`Setting_Of` and `Last_Error`. It runs `Keel.Drivers.VEML7700.I2C` on
the handle through `Keel.Device.I2C_Bus.Controller_View`.

A reading may take several integrations, as the application note's
flow chart does: call `Read_Step`; while `Done` is False, wait
`Wait_Time` and call it again (at most 12 times).

Sources: VEML7700 datasheet rev. 1.8 (document 84286) and the
application note "Designing the VEML7700 Into an Application"
(document 84323).

Not yet: the interrupt thresholds, power-saving modes and the white
channel.
