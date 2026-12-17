# keel_device_mcp2515 (experimental)

Microchip's MCP2515 stand-alone CAN controller on any
`Keel.Device.SPI_Bus` device whose bus can hold the chip select,
after nanoFramework's `Iot.Device.Mcp25xxx.Mcp2515`.
`Keel.Device.MCP2515` holds the crystal choices (8, 16 and 20 MHz)
and is proved with SPARK. `Keel.Device.MCP2515.SPI` is a generic
over a clock; its `Controller` has `Open` (reset, bit timing,
start in Normal, Listen_Only or Loopback), `Is_Open`, `Send`,
`Receive`, `Check_Health`, `Overruns_Of`, `Sent_Of` and
`Received_Of`. Frames, identifiers, bit rates and health are
`Keel.Bus.CAN`'s.

Everything that talks to the chip is `Keel.Drivers.MCP2515`, run on
the handle through `Keel.Device.SPI_Bus.Device_View`.

`Send` says `In_Use` when all three transmit buffers are waiting,
and `Io_Error` when the CAN bus is off. `Open` says `Not_Supported`
when no exact bit timing exists for the crystal and rate.

Source: MCP2515 data sheet DS20001801K (section 12, SPI
instructions; Table 13-6, SPI modes 0,0 and 1,1, at most 10 MHz).

Not yet: filters and masks (both receive buffers take every frame),
the INT pin, and one-shot mode.
