# keel_device: Keel's device layer (experimental)

**Experimental.** Not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and free to change or go. Keel's
documented GPIO API is still `Keel.GPIO`, which this layer builds
on and leaves untouched.

This crate family is the start of a library of drivers for commonly
used devices, written once against a chip-neutral pin controller and
run on any chip Keel supports. Its shape and names follow .NET
nanoFramework's `System.Device.Gpio` and `Iot.Device.*` bindings, so
a nanoFramework developer finds familiar parts; the differences are
the ones Ada and SPARK ask for: status results instead of
exceptions, polling with an explicit time instead of events and
timers, and the logic of each binding proved with SPARK.

It reworks [PR #1](https://github.com/tradevolta/keel/pull/1)
(Vincent Donkor's `Keel.IO`, `Keel.Button` and `Keel.LED`, whose
commits this branch keeps) into crates of their own, so that
`keel_core`, `Keel.Status` and `Keel.Time` stay as they are.

## The crates

| Crate | Packages | nanoFramework | SPARK |
| --- | --- | --- | --- |
| `keel_device` | `Keel.Device` (Status, Pin_Mode, Pin_Value) | `System.Device.Gpio` enums | proved |
| | `Keel.Device.Gpio` (Controller, Gpio_Pin) | `GpioController`, `GpioPin`, `GpioDriver` | off |
| | `Keel.Device.Gpio.Fake` | (test double) | off |
| | `Keel.Device.Gpio.Lines_View` | (bridge to `Keel.GPIO.Lines`) | off |
| `keel_device_button` | `Keel.Device.Button` (events, settings) | `Iot.Device.Button` | proved |
| | `Keel.Device.Button.Base` | `ButtonBase` | proved |
| | `Keel.Device.Button.Gpio` | `GpioButton` | off |
| `keel_device_led` | `Keel.Device.LED` (Blinker) | (no nanoFramework binding) | proved |
| | `Keel.Device.LED.Gpio` | | off |
| `keel_device_rp2350` | `Keel.Device.Gpio.RP2350` | a target's `GpioDriver` | off |
| `keel_device_stm32g4` | `Keel.Device.Gpio.STM32G4` | a target's `GpioDriver` | off |
| `keel_device_mcp23017` | `Keel.Device.Gpio.MCP23017` | an I2C expander as a `GpioDriver` | off |

The "proved" units have no pins and no clock: `tests/device_proof`
proves them at GNATprove level 2 with every check as an error. The
`Gpio` shells around them are thin and tested on the host with the
fake controller (`tests/device_host`).

## From nanoFramework to Keel

| nanoFramework (C#) | Keel (Ada) |
| --- | --- |
| `var gpio = new GpioController();` | `Gpio : aliased Keel.Device.Gpio.RP2350.Controller;` (one per chip crate) |
| `gpio.PinCount` | `Gpio.Pin_Count` |
| `gpio.IsPinModeSupported(15, PinMode.Output)` | `Gpio.Is_Pin_Mode_Supported (15, Output)` |
| `GpioPin led = gpio.OpenPin(15, PinMode.Output);` | `Open_Pin (Gpio, 15, Output, Led, Stat);` |
| (write after open) | `Open_Pin (..., Initial => High)`: no glitch |
| `gpio.IsPinOpen(15)` | `Gpio.Is_Pin_Open (15)` |
| `led.Write(PinValue.High)` | `Write (Led, High, Stat);` |
| `led.Read()` | `Read (Led, Value, Stat);` |
| `led.Toggle()` | `Toggle (Led, Stat);` |
| `led.PinNumber`, `led.GetPinMode()` | `Get_Pin_Number (Led)`, `Get_Pin_Mode (Led)` |
| `gpio.ClosePin(15)` / `led.Dispose()` | `Close_Pin (Led, Stat);` |
| `PinMode.Input`, `InputPullUp`, `InputPullDown`, `Output`, `OutputOpenDrain` | `Input`, `Input_Pull_Up`, `Input_Pull_Down`, `Output`, `Output_Open_Drain` |
| `PinValue.Low`, `PinValue.High` | `Low`, `High` (`Keel.GPIO.Level`) |
| `InvalidOperationException` (pin in use) | `Stat = In_Use` |
| `ArgumentException` (bad pin, bad mode) | `Stat = Invalid_Config` / `Not_Supported` |
| `ObjectDisposedException` | `Stat = Not_Open` |
| `new GpioButton(16, ...)` | `Open (Button, Gpio, 16, Now, Stat);` |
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
Gpio   : aliased Keel.Device.Gpio.RP2350.Controller;
Button : Gpio_Button (Samples => 2);   --  20 ms at a 10 ms poll
LED    : Gpio_LED;
...
Open (Button, Gpio, 16, Clock, Stat,
      Config => (Double_Press_Enabled => True, others => <>));
Open (LED, Gpio, 15, Stat);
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

## Layering and adding a chip

```
bindings   Keel.Device.Button, Keel.Device.LED, ...   (no chip)
contract   Keel.Device.Gpio.Controller                (no chip)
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
package Expander is new Keel.Device.Gpio.MCP23017 (Port);

Bus  : aliased Bus.Controller;
Gpio : aliased Expander.Controller (Port => Bus'Access,
                                    Address => 16#20#);
LED  : Gpio_Pin;
...
Open_Pin (Gpio, 0, Output, LED, Stat, Initial => High);
```

The adapter keeps shadow copies of `IODIR`, `GPPU` and `OLAT`. A
failed transfer invalidates the shadow, so the next call reads the
device back before changing it. `Last_Bus_Status` keeps the bus
result behind an `Io_Error`. The expander has pull-ups but no
pull-downs and no open-drain outputs, so those two modes report
`Not_Supported`; `Slew` is accepted and ignored.

## One address, one handle

`Keel.Bus.I2C.Device` is the bus-level counterpart of a `Gpio_Pin`:
it borrows a bus and binds one 7-bit address once, so a driver passes
only data after construction. `Keel.Bus.I2C.Device_Registers` adds
the common register read and write on top. The MCP23017 controller
uses this handle internally; a sensor driver can use the same pair
instead of taking `Port` and `Addr` on every call.

```ada
package Port is new Keel.Bus.I2C.Controller_Signature
  (Bus.Controller, Bus.Write, Bus.Read, Bus.Write_Read);
package Link is new Keel.Bus.I2C.Device (Port);
package Regs is new Keel.Bus.I2C.Device_Registers (Link);

Sensor : Link.Device (Port => Bus'Access, Addr => 16#44#);
Value  : Keel.Bus.I2C.Byte;
Stat   : Keel.Bus.I2C.Status;
...
Regs.Read_8 (Sensor, 16#00#, Value, Stat);
```

The handle is limited and borrowed: the bus must outlive it, and
there is still no bus locking between tasks. It replaces repeated
address arguments; it does not replace a bus manager.

## Capabilities as a value

`Get_Pin_Capabilities (Gpio, 16)` returns a `Pin_Capabilities`
record whose `Modes` set answers every `Pin_Mode` question at once.
The default is built from `Is_Pin_Mode_Supported`, so an existing
adapter gets the descriptor without new code; an adapter with more
to report can override it. `Get_Controller_Capabilities (Gpio)`
returns the pin count plus controller-wide `Interrupts` and
`Pin_Muxing` flags, false until an adapter supports them.

This makes the RP2350 A2 pull-down case visible before a device is
opened: the descriptor reports the same answer the open would get,
instead of leaving the caller to discover it by failure.

## What it is not yet

- **Not tasking-safe.** A controller, its pins and the bindings on
  them belong to one task (or the main loop). Under Jorvik, share
  them through a protected object of your own.
- **No interrupts.** No `ValueChanged`; bindings poll. Poll at least
  as often as the shortest window that matters.
- **GPIO only.** Buses (`System.Device.I2c`, `Spi`) and sensor
  bindings come later, on `Keel.Bus`.
- **No bus ownership or locking.** An expander controller borrows a
  bus, and several controllers may share it, but nothing arbitrates
  between tasks. That belongs in a bus manager or a protected object.
- **No address discovery.** The MCP23017 address is a construction
  parameter; a board description that assigns addresses does not
  exist yet.
- **Hardware-verified on Pico 2 W.** The reworked
  `device_button_led_pico2w` example passed its bench checks on
  2026-12-08: three boot blinks, press/release toggle, single click,
  double-press blink, a one-second hold, and reset while held. The
  STM32G4/Nucleo example has not been run on hardware. The examples'
  READMEs list the bench checks.
- `Toggle` on an open drain pin reads the pin itself, so a line held
  low from outside toggles to high.
- `Input_Pull_Down` reports `Not_Supported` on an RP2350 A2 (erratum
  RP2350-E9); the RP2350 has no open drain output.
