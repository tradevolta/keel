# keel_device_ds18b20 (experimental)

Analog Devices' (formerly Maxim's) DS18B20 1-Wire thermometer on any
`Keel.Device.One_Wire_Bus` handle, after nanoFramework's
`Iot.Device.Ds18b20`. `Keel.Device.DS18B20` holds what needs no bus
(Resolution and its configuration byte and conversion time, alarm
limits, and the scratchpad's decoding, with the undefined low bits
cleared below 12 bits) and is proved with SPARK.
`Keel.Device.DS18B20.One_Wire` is the sensor: `Open` (by ROM
code), `Open_First`, `Address`, `Is_Parasite_Powered`,
`Set_Resolution`, `Set_Alarm_Limits`, `Save`, `Recall`,
`Start_Conversion`, `Start_All`, `Is_Converting`,
`Read_Temperature` (hundredths of a degree) and `Read_Raw`.

Every scratchpad read is checked with `Keel.OneWire.CRC8`, proved
equal to the CRC's bit-by-bit definition, and an all-zero scratchpad
(a line held low, whose CRC is also zero) is refused. The ROM search
is `Keel.OneWire.Protocol`'s. Source: the DS18B20 datasheet,
19-7487, Rev 6, 7/19 (commands, Table 1's values, Table 2's
resolutions and times, the scratchpad and configuration layout).

Wiring: DQ to a GPIO with a 4.7 kΩ pull-up to 3V3, VDD to 3V3, GND
to GND. Parasite power (VDD to GND) needs a strong pull-up during a
conversion and a `Save`, which no Keel bus drives yet; power the
part from VDD. `Alarm_Search` is a named constant but has no search
behind it yet.
