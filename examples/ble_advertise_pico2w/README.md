# ble_advertise_pico2w (experimental)

A Raspberry Pi Pico 2 W advertises as **Keel-BLE** and exposes one
readable GATT characteristic whose value is `Keel`.

It uses `Keel.BLE.CYW43` and `Keel.BLE.Peripheral`. Progress is
printed on `Keel.Trace`.

```
tools/fetch-cyw43-firmware
alr -n build
```

Bench procedure: [docs/design/ble-spike.md](../../docs/design/ble-spike.md)
section 8.

Status: this example has been built but **not yet run on hardware**.
The CYW43439 firmware is fetched at build time and is not committed.
