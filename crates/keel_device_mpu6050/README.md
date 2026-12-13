# keel_device_mpu6050 (experimental)

InvenSense's MPU-6050 six-axis IMU on any `Keel.Device.I2C_Bus`
device, after nanoFramework's `Iot.Device.Mpu6050`.
`Keel.Device.MPU6050` holds what needs no bus
(Accelerometer_Range, Gyroscope_Range, Low_Pass_Filter, the sample
rate divider, Standby_Axes, register values, and `Decode`, which
turns the 14-byte burst into milli-g, milli-degrees a second and
hundredths of a degree) and is proved with SPARK: every conversion
is free of overflow and lands in its stated range.
`Keel.Device.MPU6050.I2C` is the sensor: `Open`, the setters and
their `_Of` getters, `Sleep`, `Wake`, `Reset`, `Read`,
`Read_Acceleration`, `Read_Rotation`, `Read_Temperature` and
`Calibrate_Gyroscope`.

Sources: "MPU-6000 and MPU-6050 Product Specification",
PS-MPU-6000A-00, revision 3.4 (sensitivities), and "MPU-6000 and
MPU-6050 Register Map and Descriptions", RM-MPU-6000A-00, revision
4.2 (registers, the sample-rate formula, the temperature formula
TEMP_OUT / 340 + 36.53). The address is 0x68 with AD0 low and 0x69
with AD0 high; WHO_AM_I reads 0x68 either way.

Not yet: the FIFO, wake-on-motion, the auxiliary I2C master, the
interrupt pin, and accelerometer calibration (nanoFramework's
`CalibrateGyroscopeAccelerometer` does both; this does the
gyroscope). There is no separate accelerometer and gyroscope
bandwidth: on the MPU-6050 one filter (DLPF_CFG) serves both.
