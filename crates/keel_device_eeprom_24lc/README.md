# keel_device_eeprom_24lc (experimental)

Microchip's 24LC I2C EEPROMs with a two-byte address (24LC32A to
24LC512) on any `Keel.Device.I2C_Bus` device, after nanoFramework's
`Iot.Device.At24cxx`. `Keel.Device.EEPROM_24LC` holds the address and
each part's size and page (`Part_24LC32A` 4 KiB in 32-byte pages
through `Part_24LC512` 64 KiB in 128-byte pages) and is proved with
SPARK. `Keel.Device.EEPROM_24LC.I2C` is a generic over a clock and
the part's size and page; its `Memory` has `Open`, `Is_Open`,
`Size_Of`, `Page_Size_Of`, `Read`, `Write`, `Read_Byte`,
`Write_Byte` and `Last_Bus_Status` (nanoFramework's `Read`, `Write`,
`ReadByte` and `WriteByte`).

`Keel.Drivers.EEPROM_24LC` does the work through
`Keel.Device.I2C_Bus.Controller_View`: it splits a write at page ends
(proved: no write crosses a page) and polls the chip until its write
cycle (5 ms at most) ends. Reads go out in pieces of up to 128
bytes, inside one handle transfer's limit.

Sources: Microchip's 24LC32A datasheet (DS20001713) and the 24LC64,
24LC128, 24LC256 and 24LC512 datasheets for the sizes and pages. The
address is 0x50 with A2 to A0 to GND; the straps give 0x50 to 0x57.

Not yet: the one-byte-address parts (24LC01B to 24LC16B), which put
address bits in the I2C address, and write protect.
