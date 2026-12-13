# keel_device_ssd1306 (experimental)

A 128 x 64 SSD1306 OLED on any `Keel.Device.I2c` device, after
nanoFramework's `Iot.Device.Ssd13xx`. `Keel.Device.Ssd13xx` is
the frame buffer in the controller's page layout, drawing (pixels,
lines, text in `Keel.UI.Fonts`' 8 x 8 font, as nanoFramework's
BasicFont is 8 x 8) and the start-up sequence, proved with SPARK;
`Keel.Device.Ssd13xx.Ssd1306` is the screen, whose 1 KiB buffer is
part of its record, with no heap. From the SSD1306 datasheet rev.
1.1 and its charge pump application note rev. 0.4. See
`crates/keel_device/README.md` for the nanoFramework mapping.
