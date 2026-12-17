# keel_device_tb6612 (experimental)

One channel of Toshiba's TB6612FNG dual H-bridge, after
nanoFramework's `Iot.Device.DCMotor` (`SetSpeed`).
`Keel.Device.TB6612` holds `Speed` (-100 .. 100 percent) and
`Command_For`, and is proved with SPARK.
`Keel.Device.TB6612.Motor` is a generic over `Max_Step`, the most a
speed may change in one call; its `Motor` takes IN1, IN2 and STBY as
`Keel.GPIO.Lines` outputs and the PWM input as a
`Keel.Device.PWM` handle, and has `Open` (standby), `Is_Open`,
`Arm` (with speed 0), `Disarm`, `Is_Armed`, `Set_Speed`,
`Speed_Of` and `Mode_Of`.

The interlocks and the pin table are `Keel.Drivers.TB6612`'s: a
channel drives nothing until armed, arming needs speed 0, and the
speed moves at most `Max_Step` a call, so a reversal can't slam the
motor. The pin order is that of `Keel.Drivers.TB6612.Bridge`.

Source: TB6612FNG datasheet, 2012-11-01, table "H-SW Control
Function" and "H-SW Operating Description".

Not yet: the second channel shares STBY on the chip; give both
motors the same STBY line. There is no coast through `Set_Speed`:
speed 0 is a short brake, as in the driver.
