# keel_device_ws2812 (experimental)

WS2812 / WS2812B ("NeoPixel") chains, after nanoFramework's
`Iot.Device.Ws28xx` (`Ws2812b`, its `Image`, `SetPixel`, `Clear` and
`Update`). `Keel.Device.WS2812` is the image: a static buffer sized
by a discriminant (up to 1024 pixels), a brightness, `Set_Pixel`,
`Pixel_Of`, `Clear`, `Set_Brightness`, `Wire_Bits` and `Encode` (the
chain's bytes, green, red, blue), all proved with SPARK, including
that `Set_Pixel` changes only its pixel and `Encode` puts every
channel where the wire expects it. The colour type, the GRB order
and the dimming are `Keel.Drivers.WS2812`'s.

`Keel.Device.WS2812.LED_Strip` is the chain on a `Transport_Handle`
(`Put` one pixel's 24 bits, `Latch`), with the same calls and
`Update`. Its `Bus_Adapter` makes a handle from any
`Keel.Drivers.WS2812.Strip_Signature`; on the RP2350 that is the PIO
transport `Keel.PIO.RP2350.WS2812`, which times every bit in a state
machine at 800 kbit/s. nanoFramework drives the chain from SPI
instead; Keel has no SPI or STM32G4 transport for it yet.

Source: Worldsemi's WS2812B-V5/W datasheet, V6.1 (24-bit GRB order,
most significant bit first; T0H 220 to 380 ns, T1H 580 ns to 1 µs; a
reset low time above 280 µs).

Power: each LED can draw tens of milliamps at full white, so a chain
longer than a few LEDs needs its own 5 V supply, with the grounds
joined. A 5 V LED's data input wants at least 0.7 VDD, which 3.3 V
logic doesn't reach: use a level shifter (74AHCT125).
