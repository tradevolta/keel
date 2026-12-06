# USB device

**What it does.** Makes your board a USB device: a serial port
(CDC-ACM) or a keyboard (HID). `Keel.USB` has the controller signature
and descriptors; `Keel.USB.Device.Stack` handles enumeration;
`Keel.USB.Device.CDC_ACM.Serial` and `Keel.USB.Device.HID.Keyboard` are
the classes. Polled: call `Poll` from your main loop.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.USB.RP2350` | `Keel.USB.STM32G4` |
| Connector | the micro-USB socket | PA11 (D-) / PA12 (D+) on CN10 via a USB breakout cable; the board's USB socket goes to the ST-LINK |
| Clock | `Start_USB_Clock` (48 MHz from pll_usb), clk_sys > 48 MHz | HSI48 trimmed by the CRS |
| Endpoints | single-buffered, 64 bytes | 0-6, 64 bytes |
| Conflicts | | shares PA11/PA12 with FDCAN1 |

!!! warning "Vendor and product ids"
    The examples use pid.codes' test vendor id `16#1209#` with the test
    product ids `16#0001#` and `16#0002#`. They are fine on your desk;
    don't ship a product with them. Get your own ids (from the USB-IF,
    or from pid.codes for open-source hardware).

## Main calls

| Call | What it does |
|---|---|
| `Open (Controller, Stat)` | Start the controller |
| `Device_Stack.Start`, `Device_Stack.Poll` | Enumerate and answer the host |
| `Console.Poll`, `Console.Read`, `Console.Write`, `Console.Is_Open` | CDC serial (from `Keel.USB.Device.CDC_ACM.Serial`) |
| `Keyboard.Type_Text (Text, Count)`, `Press`, `Is_Ready` | HID keyboard (from `Keel.USB.Device.HID.Keyboard`) |

The class instance must be **library level** (the stack calls it
back), so each example keeps it in a small package of its own.

Reference: [Keel.USB](../reference/keel_core/keel-usb.md),
[Keel.USB.Device.Stack](../reference/keel_core/keel-usb-device-stack.md),
[Keel.USB.Device.CDC_ACM.Serial](../reference/keel_core/keel-usb-device-cdc_acm-serial.md),
[Keel.USB.Device.HID.Keyboard](../reference/keel_core/keel-usb-device-hid-keyboard.md),
[Keel.USB.RP2350](../reference/keel_rp2350/keel-usb-rp2350.md),
[Keel.USB.STM32G4](../reference/keel_stm32g4/keel-usb-stm32g4.md).

## Example: a USB serial port (Pico 2 W)

```ada title="examples/docs_pico2w/src/serial_usb.ads"
--8<-- "examples/docs_pico2w/src/serial_usb.ads"
```

```ada title="examples/docs_pico2w/src/serial_usb.adb"
--8<-- "examples/docs_pico2w/src/serial_usb.adb"
```

```ada title="examples/docs_pico2w/src/usb_serial.adb"
--8<-- "examples/docs_pico2w/src/usb_serial.adb"
```

## Example: a one-key keyboard (Pico 2 W)

```ada title="examples/docs_pico2w/src/keys_usb.ads"
--8<-- "examples/docs_pico2w/src/keys_usb.ads"
```

```ada title="examples/docs_pico2w/src/keys_usb.adb"
--8<-- "examples/docs_pico2w/src/keys_usb.adb"
```

```ada title="examples/docs_pico2w/src/usb_keyboard.adb"
--8<-- "examples/docs_pico2w/src/usb_keyboard.adb"
```

On the NUCLEO, see the book's `book/v2_ch03_macro_pad_nucleo` project.
