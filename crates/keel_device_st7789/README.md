# keel_device_st7789 (experimental)

Sitronix's ST7789 TFT controller, as on Adafruit's 1.3-inch 240 x 240
display, on any `Keel.Device.SPI_Bus` device whose bus can hold the
chip select. nanoFramework has no ST7789 binding; the shape follows
its other display bindings. `Keel.Device.ST7789` holds the size,
`Pixel` (RGB565), `Rotation`, `Window`, `Pixels` and `RGB`, and is
proved with SPARK. `Keel.Device.ST7789.SPI` is a generic over a
clock; its `Screen` takes the SPI handle and the D/CX and reset pins
as `Keel.GPIO.Lines` outputs, and has `Open` (reset and setup),
`Is_Open`, `Rotation_Of`, `Fill`, `Start_Window` and
`Finish_Window` (DMA), and `Is_Streaming`.

Everything that talks to the panel is `Keel.Drivers.ST7789`, run on
the handle through `Keel.Device.SPI_Bus.Device_View`. A handle whose
bus can't hold the chip select makes `Open` say `Not_Supported`; a
bus without DMA makes `Start_Window` say `Not_Supported`.

Source: the ST7789V datasheet, section 9.1 (commands) and 9.1.28
(MADCTL), as cited by `Keel.Drivers.ST7789`; the panel's 240 x 240
window sits 80 rows or columns into the controller's 240 x 320 RAM
for some rotations.

Not yet: drawing single pixels or arbitrary buffers from the
processor (`Fill` is one color), and reading from the panel.
