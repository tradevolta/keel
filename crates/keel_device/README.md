# keel_device: Keel's device layer (experimental)

**Experimental.** Not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and free to change or go. Keel's
documented GPIO API is still `Keel.GPIO`, which this layer builds
on and leaves untouched.

This crate family is the start of a library of drivers for commonly
used devices, written once against a chip-neutral pin controller and
run on any chip Keel supports. The GPIO, button and LED parts
follow the design of .NET nanoFramework's
`System.Device.GPIO` and `Iot.Device.Button`, with Keel's own
names (see "GPIO naming" below); the bus handles and
the BME280 and SSD1306 bindings follow nanoFramework's binding
shape (device handles, connection-settings records, one crate per
device, Read/Write/Transfer-style operations, typed settings) but
use Keel's own names. In both cases the differences are
the ones Ada and SPARK ask for: status results instead of
exceptions, polling with an explicit time instead of events and
timers, and the logic of each binding proved with SPARK.

It reworks [PR #1](https://github.com/tradevolta/keel/pull/1)
(Vincent Donkor's `Keel.IO`, `Keel.Button` and `Keel.LED`, whose
commits this branch keeps) into crates of their own, so that
`keel_core`, `Keel.Status` and `Keel.Time` stay as they are.

## GPIO naming

The GPIO, button and LED parts keep nanoFramework's design (a pin
controller, pin handles, a button that turns polls into events)
but use Keel's names, in the same style as the bus handles:

| Before | Now |
| --- | --- |
| `Keel.Device.Gpio` (and `.Fake`, `.Lines_View`, `.RP2350`, `.STM32G4`, `.MCP23017`) | `Keel.Device.GPIO` (same children) |
| `Gpio_Pin` | `GPIO_Pin` |
| `Keel.Device.Button.Gpio`, `Gpio_Button` | `Keel.Device.Button.GPIO`, `GPIO_Button` |
| `Keel.Device.LED.Gpio`, `Gpio_LED` | `Keel.Device.LED.GPIO`, `GPIO_LED` |
| `Get_Pin_Number`, `Get_Pin_Mode` | `Pin_Number_Of`, `Pin_Mode_Of` |
| `Button.GPIO.Current` (its settings) | `Settings_Of` |

`Pin_Mode`, `Pin_Value`, `Open_Pin` and `Close_Pin` keep their
names. `Keel.GPIO` is the book's API and is not renamed.

## The crates

| Crate | Packages | nanoFramework | SPARK |
| --- | --- | --- | --- |
| `keel_device` | `Keel.Device` (Status, Pin_Mode, Pin_Value) | `System.Device.GPIO` enums | proved |
| | `Keel.Device.GPIO` (Controller, GPIO_Pin) | `GpioController`, `GpioPin`, `GpioDriver` | off |
| | `Keel.Device.GPIO.Fake` | (test double) | off |
| | `Keel.Device.GPIO.Lines_View` | (bridge to `Keel.GPIO.Lines`) | off |
| `keel_device_button` | `Keel.Device.Button` (events, settings) | `Iot.Device.Button` | proved |
| | `Keel.Device.Button.Base` | `ButtonBase` | proved |
| | `Keel.Device.Button.GPIO` | `GpioButton` | off |
| `keel_device_led` | `Keel.Device.LED` (Blinker) | (no nanoFramework binding) | proved |
| | `Keel.Device.LED.GPIO` | | off |
| `keel_device_rp2350` | `Keel.Device.GPIO.RP2350` | a target's `GpioDriver` | off |
| `keel_device_stm32g4` | `Keel.Device.GPIO.STM32G4` | a target's `GpioDriver` | off |
| `keel_device_mcp23017` | `Keel.Device.GPIO.MCP23017` | an I2C expander as a `GpioDriver` | off |
| `keel_device` | `Keel.Device.I2C_Bus` (Settings, I2C_Handle) | `System.Device.I2c`: `I2cConnectionSettings`, `I2cDevice` | off |
| | `Keel.Device.I2C_Bus.Bus_Adapter` | a target's `I2cDevice` | off |
| | `Keel.Device.SPI_Bus` (Settings, SPI_Handle) | `System.Device.Spi`: `SpiConnectionSettings`, `SpiDevice` | off |
| | `Keel.Device.SPI_Bus.Bus_Adapter` | a target's `SpiDevice` | off |
| `keel_device_bme280` | `Keel.Device.BME280` (Sampling, modes, units) | `Iot.Device.Bmxx80` enums | proved |
| | `Keel.Device.BME280.I2C` (Sensor) | `Bme280` | off |
| `keel_device_ssd1306` | `Keel.Device.OLED` (Frame_Buffer, drawing) | `Iot.Device.Ssd13xx` | proved |
| | `Keel.Device.OLED.SSD1306` (Screen) | `Ssd1306` | off |
| `keel_device` | `Keel.Device.One_Wire_Bus` (One_Wire_Handle, Search_State) | `nanoFramework.Device.OneWire`: `OneWireHost` | off |
| | `Keel.Device.One_Wire_Bus.Bus_Adapter` | a target's `OneWireHost` | off |
| `keel_device_mpu6050` | `Keel.Device.MPU6050` (ranges, filter, Decode) | `Iot.Device.Mpu6050` enums | proved |
| | `Keel.Device.MPU6050.I2C` (Sensor) | `Mpu6050` | off |
| `keel_device_ds18b20` | `Keel.Device.DS18B20` (Resolution, scratchpad) | `Iot.Device.Ds18b20` enums | proved |
| | `Keel.Device.DS18B20.One_Wire` (Sensor) | `Ds18b20` | off |
| `keel_device_ws2812` | `Keel.Device.WS2812` (Image, Encode) | `Iot.Device.Ws28xx` `Image` | proved |
| | `Keel.Device.WS2812.LED_Strip` (Strip, Transport_Handle) | `Ws2812b` | off |
| | `Keel.Device.WS2812.LED_Strip.Bus_Adapter` | (SPI in nanoFramework; a PIO state machine here) | off |
| `keel_device` | `Keel.Device.I2C_Bus.Controller_View` | (a handle as a `Keel.Bus.I2C` controller, for the `keel_drivers` generics) | off |
| `keel_device_sht4x` | `Keel.Device.SHT4x` (addresses, timing, Reading) | `Iot.Device.Sht4x` | proved |
| | `Keel.Device.SHT4x.I2C` (Sensor) | `Sht4x` | off |
| `keel_device_veml7700` | `Keel.Device.VEML7700` (address, Reading) | (no nanoFramework binding) | proved |
| | `Keel.Device.VEML7700.I2C` (Sensor) | | off |
| `keel_device_ina219` | `Keel.Device.INA219` (Settings, Config_Word) | `Iot.Device.Adc.Ina219` enums | proved |
| | `Keel.Device.INA219.I2C` (Sensor) | `Ina219` | off |
| `keel_device_eeprom_24lc` | `Keel.Device.EEPROM_24LC` (parts, In_Range) | `Iot.Device.At24cxx` | proved |
| | `Keel.Device.EEPROM_24LC.I2C` (generic; Memory) | `At24c32` .. `At24c512` | off |
| `keel_device` | `Keel.Device.SPI_Bus` Acquire, Release, Start_Stream, Finish_Stream (chip-select hold, DMA stream) | (a transaction across transfers) | off |
| | `Keel.Device.SPI_Bus.Device_View` | (a handle as a `Keel.Bus.SPI` device, for the `keel_drivers` generics) | off |
| | `Keel.Device.PWM` (Settings, PWM_Handle) | `System.Device.Pwm` | off |
| | `Keel.Device.PWM.Bus_Adapter` | a chip's PWM output | off |
| `keel_device_st7789` | `Keel.Device.ST7789` (Pixel, Rotation, Window, RGB) | (no nanoFramework binding) | proved |
| | `Keel.Device.ST7789.SPI` (generic; Screen) | | off |
| `keel_device_mcp2515` | `Keel.Device.MCP2515` (crystals) | `Iot.Device.Mcp25xxx` | proved |
| | `Keel.Device.MCP2515.SPI` (generic; Controller) | `Mcp2515` | off |
| `keel_device_tb6612` | `Keel.Device.TB6612` (Speed, Command_For) | `Iot.Device.DCMotor` | proved |
| | `Keel.Device.TB6612.Motor` (generic; Motor) | `DCMotor` | off |

The "proved" units have no pins and no clock: `tests/device_proof`
proves them at GNATprove level 2 with every check as an error. The
`GPIO` shells around them are thin and tested on the host with the
fake controller (`tests/device_host`).

## From nanoFramework to Keel

| nanoFramework (C#) | Keel (Ada) |
| --- | --- |
| `var gpio = new GpioController();` | `GPIO : aliased Keel.Device.GPIO.RP2350.Controller;` (one per chip crate) |
| `gpio.PinCount` | `GPIO.Pin_Count` |
| `gpio.IsPinModeSupported(15, PinMode.Output)` | `GPIO.Is_Pin_Mode_Supported (15, Output)` |
| `GpioPin led = gpio.OpenPin(15, PinMode.Output);` | `Open_Pin (GPIO, 15, Output, Led, Stat);` |
| (write after open) | `Open_Pin (..., Initial => High)`: no glitch |
| `gpio.IsPinOpen(15)` | `GPIO.Is_Pin_Open (15)` |
| `led.Write(PinValue.High)` | `Write (Led, High, Stat);` |
| `led.Read()` | `Read (Led, Value, Stat);` |
| `led.Toggle()` | `Toggle (Led, Stat);` |
| `led.PinNumber`, `led.GetPinMode()` | `Pin_Number_Of (Led)`, `Pin_Mode_Of (Led)` |
| `gpio.ClosePin(15)` / `led.Close()` | `Close_Pin (Led, Stat);` |
| `PinMode.Input`, `InputPullUp`, `InputPullDown`, `Output`, `OutputOpenDrain` | `Input`, `Input_Pull_Up`, `Input_Pull_Down`, `Output`, `Output_Open_Drain` |
| `PinValue.Low`, `PinValue.High` | `Low`, `High` (`Keel.GPIO.Level`) |
| `InvalidOperationException` (pin in use) | `Stat = In_Use` |
| `ArgumentException` (bad pin, bad mode) | `Stat = Invalid_Config` / `Not_Supported` |
| `ObjectDisposedException` | `Stat = Not_Open` |
| `new GpioButton(16, ...)` | `Open (Button, GPIO, 16, Now, Stat);` |
| `button.IsHoldingEnabled = true` | `Config.Holding_Enabled := True` (`Settings`, `Configure`) |
| `button.IsDoublePressEnabled = true` | `Config.Double_Press_Enabled := True` |
| `button.Press += (s, e) => ...` | `Poll (Button, Now, Events, Stat); if Events (Press) then ...` |
| `ButtonDown`, `ButtonUp`, `Press`, `DoublePress` | `Button_Down`, `Button_Up`, `Press`, `Double_Press` |
| `Holding` with `ButtonHoldingState.Started` / `Completed` | `Holding_Started` / `Holding_Completed` |
| `button.IsPressed` | `Is_Pressed (Button)` |
| double press 1.5 s, holding 2 s, no debounce | the same defaults; debounce is `Samples` polls |
| `pin.ValueChanged`, `DebounceTimeout` | not yet: poll, and debounce in the binding |
| NuGet package per binding | an Alire crate per binding (not published) |

Behaviour follows nanoFramework's `ButtonBase` source: events of one
poll come in the order `Button_Down`, `Holding_Started`, `Button_Up`,
`Press`, `Holding_Completed`, `Double_Press`; every release is a
`Press`, a hold included. One deliberate change: a release that
comes too late for a double press starts a new window, where
`ButtonBase` forgets it.

## A program

```ada
GPIO   : aliased Keel.Device.GPIO.RP2350.Controller;
Button : GPIO_Button (Samples => 2);   --  20 ms at a 10 ms poll
LED    : GPIO_LED;
...
Open (Button, GPIO, 16, Clock, Stat,
      Config => (Double_Press_Enabled => True, others => <>));
Open (LED, GPIO, 15, Stat);
loop
   Poll (Button, Clock, Events, Stat);
   if Events (Press) then
      Toggle (LED, Stat);
   end if;
   if Events (Double_Press) then
      Blink (LED, Milliseconds (250), 50, Clock, Stat);
   end if;
   Update (LED, Clock, Stat);
   Wait_Until (Clock + Milliseconds (10));
end loop;
```

`examples/device_button_led_pico2w` and
`examples/device_button_led_nucleo` run the same main program on
both boards; only `Board` differs.

## Bus devices: I2C and SPI

`Keel.Device.I2C_Bus` and `Keel.Device.SPI_Bus` are nanoFramework's
`I2cDevice` and `SpiDevice`: a handle bound to one device on a bus,
with the transfers a binding needs. A binding takes an
`I2C_Handle'Class` (or `SPI_Handle'Class`) and names no chip; the
generic `Bus_Adapter` makes a handle from any bus that matches
`Keel.Bus.I2C.Controller_Signature` (or a device that matches
`Keel.Bus.SPI.Device_Signature`): a chip's controller, or a
`keel_host` fake in the host tests. `Keel.Bus` is unchanged.

```ada
package Port is new Keel.Bus.I2C.Controller_Signature
  (Controller, Write, Read, Write_Read);   --  Keel.Bus.I2C.RP2350
package On_Bus is new Keel.Device.I2C_Bus.Bus_Adapter (Port);

Bus : aliased Controller (I2C0);
Dev : aliased On_Bus.Device (Bus'Access);
Sensor : Keel.Device.BME280.I2C.Sensor (Dev'Access);
...
Dev.Open ((Device_Address => 16#77#), Stat);
BME280.I2C.Open (Sensor, Stat);
BME280.I2C.Set_Power_Mode (Sensor, Forced, Stat);
Wait_Until (Clock + BME280.I2C.Measurement_Duration (Sensor));
BME280.I2C.Read (Sensor, Result, Stat);
```

| nanoFramework (C#) | Keel (Ada) |
| --- | --- |
| `new I2cConnectionSettings(1, 0x77)` | `(Device_Address => 16#77#)`; the bus is the adapter's `Port` |
| `I2cDevice.Create(settings)` | `Dev.Open (Settings, Stat);` |
| `i2c.Write(buf)`, `i2c.WriteByte(b)` | `Dev.Write (Buf, Stat);`, `Write_Byte (Dev, B, Stat);` |
| `i2c.Read(buf)`, `i2c.ReadByte()` | `Dev.Read (Buf, Stat);`, `Read_Byte (Dev, B, Stat);` |
| `i2c.WriteRead(w, r)` | `Dev.Write_Read (W, R, Stat);` |
| `I2cTransferResult.Status == FullTransfer` | `Stat = Ok` |
| `SlaveAddressNotAcknowledged` | `Stat = Io_Error`, `Last_Bus_Status (Dev) = No_Device` |
| `new SpiConnectionSettings(1, 17) { Mode = SpiMode.Mode3, ClockFrequency = 2_000_000 }` | `(Chip_Select_Line => 17, Mode => Mode3, Clock_Frequency => 2_000_000, others => <>)` |
| `DataBitLength`, `ChipSelectLineActiveState`, `DataFlow` | the same fields; Keel's buses take 8, `Low`, `Msb_First` (else `Not_Supported`) |
| `SpiDevice.Create(settings)` | the chip's `Attach (Chip, To_Bus_Settings (Settings), S)`, then `Dev.Open (Settings, Stat)` |
| `spi.Write`, `spi.Read`, `spi.TransferFullDuplex(w, r)` | `Dev.Write`, `Dev.Read`, `Dev.Transfer (W, R, Stat)` |
| `new Bme280(i2c)` | `Sensor : BME280.I2C.Sensor (Dev'Access); BME280.I2C.Open (Sensor, Stat);` |
| `bme.TemperatureSampling = Sampling.Standard` | `Set_Temperature_Sampling (Sensor, Standard_Resolution)`, written by the next `Set_Power_Mode` |
| `bme.FilterMode`, `bme.StandbyTime` | `Set_Filter_Mode`, `Set_Standby_Time` |
| `bme.SetPowerMode(Bmx280PowerMode.Forced)` | `Set_Power_Mode (Sensor, Forced, Stat)` |
| `bme.GetMeasurementDuration()` | `Measurement_Duration (Sensor)` (microseconds) |
| `Bme280ReadResult r = bme.Read()` | `Read (Sensor, R, Stat)`: hundredths of a degree, pascals, hundredths of a percent, each with a `_Valid` flag |
| `new Ssd1306(i2c, DisplayResolution.OLED128x64)` | `Screen : SSD1306.Screen (Dev'Access); SSD1306.Open (Screen, Stat);` (128 x 64 only) |
| `ClearScreen()`, `DrawPixel`, `DrawHorizontalLine`, `DrawVerticalLine`, `DrawString` | `Clear`, `Draw_Pixel`, `Draw_Horizontal_Line`, `Draw_Vertical_Line`, `Draw_String` (8 x 8 font, size 1) |
| `Display()` | `Flush (Screen, Stat)` |
| `SendCommand(...)` | `Write_Command (Screen, Bytes, Stat)` |

**Names.** The design follows nanoFramework's binding shape; the
names are Keel's own, in the style of `Keel.Bus.I2C`, `Keel.Bus.SPI`
and `Keel.Drivers.*`:

| Earlier name (nanoFramework-style) | Keel name |
| --- | --- |
| `Keel.Device.I2c` / `Spi` | `Keel.Device.I2C_Bus` / `SPI_Bus` |
| `I2c_Device` / `Spi_Device` | `I2C_Handle` / `SPI_Handle` |
| `Connection_Settings` | `Settings` |
| `Get_Connection_Settings` | `Settings_Of` |
| `Create` / `Dispose` (handles) | `Open` / `Close` |
| `Spi_Mode` | `Clock_Mode` (as `Keel.Bus.SPI.Clock_Mode`) |
| `Transfer_Full_Duplex` | `Transfer` |
| `Chip_Select_Line_Active_State`, `Data_Flow` | `Chip_Select_Active`, `Ordering` |
| `Keel.Device.Bmxx80` / `.Bme280` | `Keel.Device.BME280` / `.BME280.I2C` |
| `Sampling` literal `Standard` | `Standard_Resolution` |
| `Power_Mode` literal `Sleeping` | `Sleep` |
| `Get_Measurement_Duration` | `Measurement_Duration` |
| `Read_Result` | `Reading` |
| `Default_I2c_Address`, `Secondary_I2c_Address` | `Default_I2C_Address`, `Alternate_I2C_Address` |
| `Keel.Device.Ssd13xx` / `.Ssd1306` | `Keel.Device.OLED` / `.OLED.SSD1306` |
| `Display`, `Clear_Screen`, `Send_Command` | `Flush`, `Clear`, `Write_Command` |
| `Get_Buffer` | `Buffer_Of` |

Handles and bindings report `Keel.Device.Status`: a bad length is
`Invalid_Config` (I2C transfers hold 1 to 255 bytes, as
`Keel.Bus.I2C` does), a call before `Open` or `Open` is
`Not_Open`, and a bus failure is `Io_Error`. The BME280's
arithmetic is `Keel.Drivers.BME280`'s, already proved; the
SSD1306's frame buffer indexing and drawing are proved here, with
off-screen drawing clipped. `examples/device_weather_oled_pico2w`
puts both on one bus of a Pico 2 W.

## Layering and adding a chip

```
bindings   Keel.Device.Button, Keel.Device.LED, ...   (no chip)
contract   Keel.Device.GPIO.Controller                (no chip)
adapter    keel_device_rp2350, keel_device_stm32g4    (one per chip)
HAL        Keel.GPIO.RP2350, Keel.GPIO.STM32G4        (unchanged)
```

A new chip needs one new adapter crate that implements the seven
operations of `Controller` over that chip's `Keel.GPIO` HAL; nothing
above it changes. Pin numbers go to 255, so a chip with more pins,
or a numbering of its own (the STM32G4 adapter numbers sixteen to a
port), fits. The adapters keep their HAL pin objects in the
controller, one slot per pin, with no heap and no named object per
pin, and the HAL's own ownership still applies: a pin opened here
can't also be claimed through `Keel.GPIO`.

## An expander as a controller

`keel_device_mcp23017` is the first controller that is not on the
chip: a 16-pin MCP23017 behind I2C. It takes any bus that matches
`Keel.Bus.I2C.Controller_Signature`, borrows it, and binds to one
7-bit address. Pins 0 to 7 are port A, 8 to 15 port B. Several
expanders can share one bus, each with its own controller and address:

```ada
package Port is new Keel.Bus.I2C.Controller_Signature
  (Bus.Controller, Bus.Write, Bus.Read, Bus.Write_Read);
package Expander is new Keel.Device.GPIO.MCP23017 (Port);

Bus  : aliased Bus.Controller;
GPIO : aliased Expander.Controller (Port => Bus'Access,
                                    Address => 16#20#);
LED  : GPIO_Pin;
...
Open_Pin (GPIO, 0, Output, LED, Stat, Initial => High);
```

The adapter keeps shadow copies of `IODIR`, `GPPU` and `OLAT`. A
failed transfer invalidates the shadow, so the next call reads the
device back before changing it. `Last_Bus_Status` keeps the bus
result behind an `Io_Error`. The expander has pull-ups but no
pull-downs and no open-drain outputs, so those two modes report
`Not_Supported`; `Slew` is accepted and ignored.

## Hardware status

- **Pico 2 W: verified.** The reworked
  `device_button_led_pico2w` example passed its bench checks on
  2026-12-08: three boot blinks, press/release toggle, single click,
  double-press blink, a one-second hold, and reset while held. The
  STM32G4/Nucleo example has not been run on hardware. The examples'
  READMEs list the bench checks.

## What it is not yet

- **Not tasking-safe.** A controller, its pins and the bindings on
  them belong to one task (or the main loop). Under Jorvik, share
  them through a protected object of your own.
- **No interrupts.** No `ValueChanged`; bindings poll. Poll at least
  as often as the shortest window that matters.
- **Twelve bus bindings so far.** BME280, SSD1306, MPU6050, SHT4x,
  VEML7700, INA219 and the 24LC EEPROMs (I2C), ST7789 and MCP2515
  (SPI), TB6612 (PWM and GPIO), DS18B20 (1-Wire) and WS2812 (PIO on
  the RP2350). The SHT4x, VEML7700, INA219 and 24LC bindings run the
  `keel_drivers` drivers unchanged on a handle
  (`Keel.Device.I2C_Bus.Controller_View`); ST7789 and MCP2515 do the
  same through `Keel.Device.SPI_Bus.Device_View`, which needs a
  handle whose bus can hold the chip select (`Bus_Adapter` can).
  The 1-Wire handle reuses `Keel.OneWire.Protocol` and its proved
  CRC-8; the RP2350 bus is the PIO one, `Keel.OneWire.RP2350`.
- **Bus settings belong to the bus.** I2C speed is the
  controller's `Open`; SPI chip select, mode and clock are the
  chip's `Attach`.
- **No bus ownership or locking.** An expander controller borrows a
  bus, and several controllers may share it, but nothing arbitrates
  between tasks. That belongs in a bus manager or a protected object.
- **No address discovery.** The MCP23017 address is a construction
  parameter; a board description that assigns addresses does not
  exist yet.
- `Toggle` on an open drain pin reads the pin itself, so a line held
  low from outside toggles to high.
- `Input_Pull_Down` reports `Not_Supported` on an RP2350 A2 (erratum
  RP2350-E9); the RP2350 has no open drain output.
