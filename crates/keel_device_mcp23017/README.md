# keel_device_mcp23017: an I2C expander as a GPIO controller

**Experimental.** The MCP23017 is a 16-pin I2C expander. This crate
implements `Keel.Device.Gpio.Controller` over any bus that matches
`Keel.Bus.I2C.Controller_Signature`, so buttons, LEDs and other
bindings written against the device layer can use expander pins
without knowing they are off-chip.

## Binding a bus and an address

```ada
package Port is new Keel.Bus.I2C.Controller_Signature
  (Bus.Controller, Bus.Write, Bus.Read, Bus.Write_Read);
package Expander is new Keel.Device.Gpio.MCP23017 (Port);

Bus  : aliased Bus.Controller;
Gpio : aliased Expander.Controller (Port => Bus'Access,
                                    Address => 16#20#);
LED  : Gpio_Pin;
Stat : Keel.Device.Status;
...
Open_Pin (Gpio, 0, Output, LED, Stat, Initial => High);
```

Pins 0 to 7 are port A bits 0 to 7; pins 8 to 15 are port B bits 0 to
7. The controller borrows the bus and must outlive every `Gpio_Pin`
opened on it. Several controllers can share a bus at different
addresses, but they are not tasking-safe and do not lock the bus.
Internally the controller binds the bus and address once in a
`Keel.Bus.I2C.Device` handle, so register access names only the
register and the data.

## Modes

| Mode | MCP23017 |
| --- | --- |
| `Input` | input, no pull-up |
| `Input_Pull_Up` | input with the port's pull-up |
| `Input_Pull_Down` | `Not_Supported`: the chip has no pull-downs |
| `Output` | push-pull output |
| `Output_Open_Drain` | `Not_Supported`: the chip has no open-drain outputs |

`Slew` is accepted and ignored.

## Failure behavior

The controller keeps shadow copies of the direction, pull-up and
output-latch registers. If a transfer fails, the shadow is marked
invalid and the call returns `Io_Error`; the next operation reads the
registers back from the device before changing them.
`Last_Bus_Status` returns the underlying `Keel.Bus.I2C.Status` for
diagnostics. Opening an output writes the latch before changing the
direction, so the pin starts at the requested level without a
glitch.

## Tests

`tests/device_host` drives this controller through a fake I2C target
with an MCP23017-shaped register file. The checks cover output
latch/direction, input pull-up and readback, unsupported modes,
invalid pin numbers, bus-failure recovery and close.
