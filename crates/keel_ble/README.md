# keel_ble: SPARK BLE codecs and a minimal peripheral (experimental)

**Experimental.** It is not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and may change or be removed.

Part of the Volume 3 Chapter 3 risk spike in
[docs/design/ble-spike.md](../../docs/design/ble-spike.md).

| Package | What it is | SPARK |
|---|---|---|
| `Keel.BLE` | Byte arrays, `BLE_Status`, addresses, 128-bit UUIDs | yes |
| `Keel.BLE.HCI` | H4 command, event and ACL codecs | yes, proved |
| `Keel.BLE.AD` | Advertising data encoder and walker | yes, proved |
| `Keel.BLE.ATT` | ATT PDUs for a one-characteristic GATT server | yes, proved |
| `Keel.BLE.L2CAP` | Basic L2CAP header, ATT CID 0x0004 | yes, proved |
| `Keel.BLE.Transport` | HCI transport interface (`Open`/`Close`/`Send`/`Receive`/`Service`) | no |
| `Keel.BLE.Fake` | Host controller that answers the bring-up commands | no |
| `Keel.BLE.Peripheral` | Polled advertiser and GATT server | no |

The Pico 2 W transport is `keel_ble_cyw43`. Host tests:
`tests/ble_host`. Proof: `tests/ble_proof`.
