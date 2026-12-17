# keel_device_ina219 (experimental)

TI's INA219 current and power monitor on any `Keel.Device.I2C_Bus`
device, after nanoFramework's `Iot.Device.Adc.Ina219`.
`Keel.Device.INA219` holds what needs no bus, as Keel names it:
`Bus_Voltage_Range`, `PGA_Sensitivity`, `ADC_Resolution_Or_Samples`
and `Operating_Mode` (nanoFramework's four enums), a `Settings`
record whose defaults are the reset value 0x399F, and `Config_Word`;
it is proved with SPARK. `Keel.Device.INA219.I2C` is the sensor:
`Open`, `Set_Settings`, `Settings_Of`, `Set_Calibration`,
`Is_Calibrated`, `Calibration_Of`, `Read_Bus_Voltage` (mV),
`Read_Shunt_Voltage` (uV), `Read_Current` (uA), `Read_Power` (uW)
and `Reset`.

The register access, calibration and conversions are
`Keel.Drivers.INA219`'s, instantiated over the handle (big-endian
16-bit registers behind a pointer byte). Current and power need a
calibration first; until then they say `Invalid_Config`.

Source: INA219 datasheet SBOS448G (Figure 19 and Tables 4 to 6 for
the configuration register, Equations 1 to 4 for the calibration,
current and power). The address is 0x40 with A1 and A0 to GND; the
straps give 0x40 to 0x4F.

Not yet: the conversion-ready flag is read but not returned, and
there is no triggered-mode helper.
