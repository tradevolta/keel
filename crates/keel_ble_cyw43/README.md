# keel_ble_cyw43: CYW43439 HCI transport (experimental)

**Experimental.** Pico 2 W only. Not run on hardware in this spike.

`Keel.BLE.CYW43.CYW43_Handle` is a `Keel.BLE.Transport`. `Open` powers
the CYW43439, loads the Wi-Fi+BT firmware (`wb43439A0_…`) and the
Bluetooth patch blob (`cyw43_btfw_43439.h`), and starts HCI over the
shared gSPI bus. Packets on the Ada side are H4; the C shim adds and
strips the CYW43 4-octet header.

The cyw43-driver sources are the ones already vendored in
`keel_net_cyw43`. The BT bus implementation is Raspberry Pi's
`cybt_shared_bus` (BSD-3-Clause), under `vendor/cybt_shared_bus/`.
Firmware is fetched by `tools/fetch-cyw43-firmware` and is never
committed.

This crate and `keel_net_cyw43` both own `cyw43_state`. Do not link
them into the same image. Concurrent Wi-Fi and BLE is later work.

Status: built for the Pico 2 W; not yet run on hardware.
