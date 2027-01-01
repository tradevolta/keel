# Design: BLE on the Pico 2 W CYW43439 (risk spike)

* Status: spike complete on the host and in the cross-build; **not
  run on hardware**
* Base: `main` after IoT phase 3
* Scope: Volume 3 Chapter 3 of *Bare Metal to Cloud with Ada*. The
  output is a go/no-go with evidence, not a full BLE stack.
* Book-facing APIs (`Keel.GPIO`, `Keel.Bus`, `Keel.Status`) are
  unchanged.

## 1. Summary

The Pico 2 W's Infineon CYW43439 is a Wi-Fi + Bluetooth combo. The
RP2350 already talks to it over bit-banged gSPI in `keel_net_cyw43`
(Wi-Fi only, `CYW43_ENABLE_BLUETOOTH=0`). Bluetooth uses the **same
gSPI bus**. HCI packets ride a 4-octet header (3-octet length, then
the H4 packet type). A separate Bluetooth patch blob is downloaded
after the combo firmware.

This spike:

1. Documents the transport, firmware, what cyw43-driver and pico-sdk
   already provide, and the licences.
2. Adds `crates/keel_ble` (0.1.0-dev): SPARK HCI / AD / ATT / L2CAP
   codecs, an HCI transport interface, a host fake, and a polled
   peripheral that advertises a name and serves one characteristic.
3. Adds `crates/keel_ble_cyw43`: the CYW43 BT transport glue, and
   `examples/ble_advertise_pico2w`.
4. Gives Vincent a bench procedure (section 8).

**Recommendation: GO**, conditional on the bench test in section 8.
A chapter-quality BLE-only peripheral (advertise, connect, one
readable characteristic, disconnect and re-advertise, no pairing) is
about **8–12 further days** after a successful bench. Concurrent
Wi-Fi + BLE is extra. If the bench fails at HCI bring-up, fall back
to Wi-Fi telemetry (section 6).

## 2. How BLE works on the CYW43439

### 2.1 Hardware

The Pico 2 W datasheet connects the CYW43439 to the RP2350 on four
pins: WL_ON GP23, DATA/IRQ GP24, CS GP25, CLK GP29. That is the same
half-duplex gSPI `keel_net_cyw43` already bit-bangs. Bluetooth does
not get its own UART on this board (`CYW43_ENABLE_BLUETOOTH_OVER_UART`
is the other cyw43-driver option, unused here).

The radio is Bluetooth 5.2, Classic and LE, sharing the antenna with
Wi-Fi. This spike is LE peripheral only.

### 2.2 Firmware

On every power-up the host downloads:

| Blob | File (cyw43-driver tree) | Role |
|---|---|---|
| Combo firmware + CLM | `wb43439A0_7_95_49_00_combined.h` when BT is enabled; `w43439A0_…` for Wi-Fi only | WLAN firmware, padded, plus the country matrix |
| NVRAM | `wifi_nvram_43439.h` | Board RF calibration |
| BT patch | `cyw43_btfw_43439.h` (6970 octets at the pinned commit) | PatchRAM for the BT core |

The BT blob format is documented in cyw43-driver `firmware/README.md`:
a version string, then records of `(count, address, address type,
data)`. pico-sdk's `cybt_fw_download` walks those records and writes
them into the BT core over the backplane.

`tools/fetch-cyw43-firmware` now also fetches the three BLE headers
into `crates/keel_ble_cyw43/firmware/`. They are never committed
(`LICENSING.md`).

### 2.3 HCI transport over gSPI

cyw43-driver, with `CYW43_ENABLE_BLUETOOTH=1`:

- loads the `wb*` combo firmware instead of `w*`;
- enables the BT interrupt bits in `cyw43_ll.c`;
- exposes `cyw43_bluetooth_hci_init`, `_read`, `_write`;
- from `cyw43_poll`, if `cyw43_ll_bt_has_work`, calls
  `cyw43_bluetooth_hci_process`.

The driver **declares** `cyw43_btbus_init/read/write` in
`cyw43_btbus.h` and **does not define them**. Raspberry Pi's pico-sdk
does, in `src/rp2_common/pico_cyw43_driver/cybt_shared_bus/`. That
code:

1. downloads the BT patch;
2. waits for BT ready and awake;
3. sets host ready and toggles the BT interrupt;
4. reads and writes HCI through circular buffers in the chip RAM.

On the wire, each packet is:

```
[len0 len1 len2] [H4 type] [HCI payload…]
```

`cyw43_bluetooth_hci_write` fills the three length octets; the caller
sets the type in header octet 3. Buffers must be 4-octet aligned.
Keel's Ada transport speaks ordinary H4 (`type | payload`); the C
shim converts.

`cyw43_bluetooth_hci_process` is also undefined in cyw43-driver.
pico-sdk's BTstack transport implements it. Keel's shim provides an
empty body; Ada `Service` polls.

### 2.4 What the vendored pieces already provide

| Piece | In Keel today | Needed for BLE |
|---|---|---|
| cyw43-driver 2.0 C sources | vendored in `keel_net_cyw43` (MIT) | same sources, `CYW43_ENABLE_BLUETOOTH=1` |
| `cyw43_btbus.h` | vendored | yes |
| `cyw43_btbus.c` | **not** in cyw43-driver | provided by pico-sdk `cybt_shared_bus` |
| Wi-Fi firmware `w43439…` | fetched | replaced by `wb43439…` for a BT build |
| BT patch `cyw43_btfw_43439.h` | not fetched before this spike | fetched, not committed |
| BTstack | not in Keel | **not used** (section 5) |
| Ada HCI / GATT | none before this spike | `keel_ble` |

Keel does not take a pico-sdk dependency. The four `cybt_shared_bus`
files are vendored into `keel_ble_cyw43` with a static
`cyw43_malloc` so the download path stays heap-free.

## 3. Licensing

| Component | Licence | Notes for the book |
|---|---|---|
| Keel Ada | Apache-2.0 | unchanged |
| cyw43-driver C | MIT (since 2 September 2026; earlier RP / non-commercial split) | already vendored |
| CYW43439 Wi-Fi firmware and CLM | Infineon / Cypress Permissive Binary License 1.0: binary redistribution, no reverse engineering, copyright notice | fetched, never committed |
| CYW43439 BT patch blob | same Permissive Binary License | fetched, never committed |
| pico-sdk `cybt_shared_bus` | BSD-3-Clause | vendored |
| BTstack (BlueKitchen) | non-commercial by default | **not used** |
| BTstack on Pico W / Pico 2 W | Raspberry Pi `LICENSE.RP`: use with those products and Customer Products | would apply only if Keel wrapped BTstack |

A book sold with example firmware is a redistribution. Fetching the
blobs at build time, as Wi-Fi already does, keeps the git history
clear of the binary licence. Wrapping BTstack would add a second
licence the reader must accept, and `LICENSE.RP` is tied to Raspberry
Pi products.

## 4. Prototype delivered

| Crate / test | Evidence |
|---|---|
| `keel_ble` | host build |
| `tests/ble_host` | 39 checks: codecs, AD, ATT, L2CAP, fake advertise / connect / read / discover |
| `tests/ble_proof` | GNATprove 16.1.0, `--level=2`, **564 checks, 0 unproved** |
| `keel_ble_cyw43` | RP2350 cross-build, including C driver, `cybt_shared_bus`, fetched firmware |
| `examples/ble_advertise_pico2w` | RP2350 cross-build |

**Not run on hardware.** The CYW43 transport, firmware download and
on-air advertising are compile-checked only.

The peripheral is intentionally small: HCI Reset, event masks, Read
BD_ADDR, advertising parameters / data / scan response / enable, LE
Connection Complete, L2CAP ATT, Exchange MTU, Read By Group Type,
Read By Type, Find Information (16-bit UUIDs), Read, Write of the
CCCD. No pairing, no bonding, no notifications in the bench path
(the CCCD write is accepted and ignored).

GATT layout:

| Handle | What |
|---|---|
| 1 | Primary service `6b65656c-0001-4000-8000-00805f9b34fb` |
| 2 | Characteristic declaration, Read, value handle 3 |
| 3 | Characteristic value `6b65656c-0002-4000-8000-00805f9b34fb`, default `"Keel"` |
| 4 | CCCD `0x2902` |

`keel_ble_cyw43` and `keel_net_cyw43` both own `cyw43_state`. A
single image must not link both.

## 5. Options

Effort is engineering days of focused work after this spike, not
calendar time.

### (a) Native Ada HCI + minimal host — recommended

SPARK codecs (done) plus a polled host: GAP advertising, L2CAP fixed
channel, ATT/GATT server with one service (prototype done), then
hardware bring-up, nRF Connect interop, disconnect / re-advertise,
and a chapter narrative.

**Remaining: 8–12 days** for a BLE-only chapter-quality peripheral.
Reasoning: the codecs and the host fake already run; the C transport
cross-builds; the unknown is on-air bring-up (firmware download,
HCI Reset, advertising). Pairing, LE Secure Connections, and
Wi-Fi coexistence are out of the first chapter.

Fits Keel: parsers of untrusted radio input stay in SPARK; no
BTstack licence; no pico-sdk.

### (b) Wrap BTstack in C behind an Ada binding

pico-sdk already has `hci_transport_cyw43` and a GATT server. A
thin Ada binding could advertise in **4–6 days** if BTstack and
pico-sdk HAL are accepted.

Costs: BTstack is a large C stack; default licence is
non-commercial; `LICENSE.RP` limits commercial use to Raspberry Pi
products; Keel currently builds without pico-sdk; the book would
teach wrapping C rather than a proved codec. Rejected for Chapter 3.

### (c) Fallback: Wi-Fi telemetry

`examples/net_mqtt_tls_pico2w` already publishes a reading over MQTT
on TLS (built, not yet run on hardware). If the BLE bench fails at
HCI init, Chapter 3 can stay on Wi-Fi telemetry and treat BLE as a
later spike. **0 extra days** of BLE work; the chapter outcome
changes.

## 6. Risks

| Risk | Mitigation |
|---|---|
| BT firmware download or HCI Reset fails on the bit-banged bus | Bench section 8; fallback (c) |
| Shared `cyw43_state` with Wi-Fi | BLE example does not link `keel_net_cyw43` |
| 128-bit characteristic UUID vs Find Information format 1 | Discovery uses Read By Type; Find Info reports 16-bit declarations |
| Concurrent Wi-Fi + BLE buffer corruption (pico-sdk notes this) | Out of chapter scope |
| Style / proof regressions | `tests/ble_host`, `tests/ble_proof`, CI |

## 7. What a GO still needs

1. Vincent runs section 8 on a Pico 2 W.
2. If nRF Connect sees `Keel-BLE` and reads `Keel`, proceed with (a).
3. If Open fails or nothing advertises, record the Trace line and
   take fallback (c) for the chapter, keeping the SPARK codecs.

## 8. Bench test (Pico 2 W)

**Not yet run.** Hardware required: Raspberry Pi Pico 2 W, USB
cable, a phone with **nRF Connect for Mobile** (Nordic Semiconductor;
Android or iOS). Optional: a debug probe for `Keel.Trace`.

### 8.1 Build and flash

```
tools/fetch-cyw43-firmware
cd examples/ble_advertise_pico2w
alr -n build
```

Hold BOOTSEL, plug in the Pico 2 W, copy
`examples/ble_advertise_pico2w/bin/ble_advertise.uf2` to the
`RP2350` drive. Or `tools/flash uf2 examples/ble_advertise_pico2w`.

### 8.2 Trace (optional)

On RTT, expect:

```
CYW43 HCI up
state STARTING
state ADVERTISING
```

After a phone connects: `state CONNECTED`. After disconnect:
`state STARTING` then `state ADVERTISING`.

If the first line never appears, `Open` failed (`CYW43 BLE: IO_ERROR`
or similar): stop and report that line. That is a no-go for on-air
BLE until the transport is fixed.

### 8.3 Phone: nRF Connect

1. Open nRF Connect, Scanner, Scan.
2. Find **Keel-BLE**. RSSI is typically stronger than −80 dBm at
   arm's length.
3. The advertisement should include flags (LE General Discoverable,
   BR/EDR not supported) and the complete local name `Keel-BLE`.
   The scan response should include the 128-bit service UUID
   `6b65656c-0001-4000-8000-00805f9b34fb`.
4. Connect. Discover services.
5. Open the Keel service, characteristic
   `6b65656c-0002-4000-8000-00805f9b34fb`.
6. Read. Expected value: UTF-8 `Keel` (hex `4B 65 65 6C`).
7. Disconnect. The board should advertise again.

Pass: steps 2, 6 and 7 succeed. Fail: no advertisement, connect
fails, or the read is empty / wrong. Record screenshots of the
scanner and the characteristic read.

### 8.4 What this bench does not test

Pairing, bonding, notifications, writes to the characteristic
value, Wi-Fi at the same time, and Classic Bluetooth.

## 9. Recommendation

**GO** for option (a), native Ada, **conditional on section 8**.
Estimated remaining work for a chapter-quality BLE-only peripheral:
**8–12 days**. If the bench fails at HCI bring-up: **no-go for
Chapter 3 BLE**, fallback (c) Wi-Fi telemetry.
