# Keel 1.0 bench checklist

One checklist for every Phase 2, 3, 4 and 6 bench run of the
[1.0 roadmap](../roadmap-1.0.md). Sessions are grouped by wiring so a
board can stay on the bench while several programs run.

Names below are directories or programs that exist in `examples/`,
`tests/` or `book/`. Future work (BLE, `keel_boot`, the Weather Node)
is named by description until those programs land; do not invent
crate names for them.

Networking examples are built by CI and have not yet been run on
hardware. Fill the result line after the run.

Pin numbers come from `Keel.Boards.Pico_2_W`,
`Keel.Boards.Nucleo_G474RE`, and the example or book sources named
in each row.

Which of the optional parts Vincent has (W5500, ATECC608B, SD card,
CAN transceivers, ESP32 coprocessor) is still an open decision. If a
part is absent, write that on the result line and leave the rest of
the row blank.

## Parts list

| Part | Used for | Required for |
|---|---|---|
| Raspberry Pi Pico 2 W | Primary board | Every Pico 2 W row |
| ST NUCLEO-G474RE | Secondary board | Every NUCLEO row |
| Debug Probe or USB-UART on Pico 2 W GP0/GP1, or RTT | Pico 2 W console (`Keel.Trace` / UART0) | Pico 2 W runs |
| ST-LINK virtual COM (LPUART1 PA2/PA3) | NUCLEO console | NUCLEO runs |
| WIZnet W5500 module (W5500-EVB-Pico pinout) | Wired Ethernet | W5500 MQTT |
| Ethernet cable, switch, DHCP or static LAN | W5500 and CYW43 | Networking rows |
| 2.4 GHz Wi-Fi AP | CYW43 join | Wi-Fi, TLS, soak |
| Mosquitto (plain 1883 and TLS 8883) | MQTT broker | MQTT rows |
| Broker CA, server cert and key | TLS | MQTT over TLS |
| ATECC608B breakout, I2C, address `16#60#` | TLS client key in the element | MQTT TLS with ATECC608B |
| microSD card, FAT32 | SD/FAT | Pico 2 W SD rows |
| microSD SPI breakout, or Adafruit 1.3-inch display board with the card CS on GP17 | SD wiring | Pico 2 W SD rows |
| CAN transceiver (SN65HVD230 or the transceiver on an MCP2515 module) | FDCAN / MCP2515 | CAN telemetry |
| 120 ohm termination at each end of the CAN pair | CAN bus | CAN telemetry |
| Second CAN node (Pico 2 W + MCP2515, `v2_ch02_telemetry_bus`) | Two-node telemetry | G4 FDCAN telemetry |
| Logic analyzer | SPI, I2C, CAN, CYW43 gSPI | Capture column |
| 3V3 supply, common GND | All modules | All rows |

On-board, no extra module: Pico 2 W CYW43439 (Wi-Fi; BLE later);
NUCLEO LD2 and B1; both boards' flash for `Keel.FS.KV`.

## How to fill a row

1. Wire only the group you are in.
2. Build the named program from its crate directory (`alr -n build`).
   For CYW43, run `tools/fetch-cyw43-firmware` first.
3. Flash, capture the serial or RTT log, and keep any logic-analyzer
   trace the row asks for.
4. Write the result line: pass, fail, or part absent, with the date.

---

## Group A — Pico 2 W, W5500 on SPI0

Leave this wiring up for W5500 MQTT, a W5500 soak, and (when a board
program exists) a DNS lookup on the W5500.

### A1. W5500 MQTT on the Pico 2 W (Phase 2)

| Field | Value |
|---|---|
| Example / test | `examples/net_mqtt_w5500_pico2w` (program `mqtt_temp`). Host companion: `tests/w5500_host` |
| Board | Pico 2 W |
| Parts | W5500 module, Ethernet, Mosquitto on 1883, console |
| Wiring | W5500-EVB-Pico pins, SPI0 mode 0, 20 MHz. MISO GP16 (pin 21), CSn GP17 (pin 22), SCLK GP18 (pin 24), MOSI GP19 (pin 25), RSTn GP20 (pin 26), INTn GP21 (pin 27) optional and unused, 3V3 pin 36, GND pin 23. Console UART0: TX GP0, RX GP1 (`Keel.Boards.Pico_2_W`) |
| Addresses | Board 192.168.1.50/24, gateway 192.168.1.1, broker 192.168.1.10:1883, MAC `02:4B:45:45:4C:01`. Change the constants in `src/mqtt_temp.adb` for the bench LAN |
| Steps | 1. Start Mosquitto with `listener 1883 0.0.0.0` and `allow_anonymous true`. 2. `mosquitto_sub -h <broker> -t keel/pico2w/temp -F '%x'`. 3. Build and flash. 4. Watch the console and the subscriber for at least three publishes (30 s) |
| Expected output | Console: `W5500 up`, `TCP connect: OK`, `MQTT connect: OK`, then `publish N: OK` every 10 s. Subscriber: CBOR map, for example `a2 61 74 19 08 66 61 6e 01` (`{"t": 2150, "n": 1}`) |
| Capture | Serial or RTT log of the boot and three publishes. Logic analyzer on SCLK/MOSI/MISO/CSn/RSTn for the reset pulse (RSTn low ≥ 1 ms) and the first SPI frames |
| Result | Date: ____  Pass / fail / part absent: ____  Notes: ____ |

### A2. DNS (Phase 2)

| Field | Value |
|---|---|
| Example / test | Host: `tests/net_host` (builds and parses DNS messages, lookups on `Keel.Net.Fake`). There is no `examples/` program that calls `Keel.Net.Resolvers`. `examples/net_mqtt_w5500_pico2w` stores a DNS server address in `Settings` and talks to a numeric broker address |
| Board | Host for `net_host`. Pico 2 W + W5500 if a board DNS program is added later |
| Parts | For the host test: none. For a later board run: W5500 wiring of group A, plus a DNS server on the LAN |
| Wiring | Host: none. Board: same as A1 |
| Steps | 1. From `tests/net_host`, `alr -n build` and run `bin/net_host`. 2. Confirm the DNS cases pass (query build, response parse, spoofed source ignored, retry, timeout). 3. On hardware, do not invent a program: if no board DNS example exists, write "no board DNS example" on the result line |
| Expected output | `net_host` reports the DNS checks as passed. A later board run should print the resolved A record and `Name_Not_Resolved` for a missing name |
| Capture | Host test stdout. Board: serial log of the lookup, logic analyzer optional |
| Result | Date: ____  Host `net_host`: ____  Board: ____  Notes: ____ |

### A3. W5500 MQTT soak (Phase 2)

| Field | Value |
|---|---|
| Example / test | `examples/net_mqtt_w5500_pico2w` |
| Board | Pico 2 W |
| Parts | Same as A1 |
| Wiring | Same as A1 |
| Steps | Leave A1 running for 2 hours. Unplug and replug Ethernet once after 30 minutes. Confirm the program reconnects after 5 s (`Retry_At` in `mqtt_temp.adb`) |
| Expected output | `n` in the CBOR payload keeps climbing. After the cable cycle, `TCP connect` / `MQTT connect` appear again and publishes resume |
| Capture | Full serial log. Subscriber log with timestamps. Count of missed 10 s slots |
| Result | Date: ____  Duration: ____  Reconnect after cable pull: ____  Notes: ____ |

---

## Group B — Pico 2 W, CYW43 Wi-Fi (on-board radio)

The CYW43439 is already wired on the Pico 2 W: power-on GP23, data/IRQ
GP24, CS GP25, clock GP29 (`Keel.Boards.Pico_2_W`). No jumper wires
for the radio. Fetch firmware with `tools/fetch-cyw43-firmware`.

SSID, key, broker and CA PEM are constants in
`examples/net_mqtt_tls_pico2w/src/mqtt_tls.adb`. Change them before
the run. The committed CA PEM is a placeholder.

### B1. CYW43 Wi-Fi join and DHCP (Phase 2)

| Field | Value |
|---|---|
| Example / test | `examples/net_mqtt_tls_pico2w` (program `mqtt_tls`). Host companion: `tests/lwip_host` (DHCP lease on the virtual wire) |
| Board | Pico 2 W |
| Parts | Wi-Fi AP with DHCP, console |
| Wiring | On-board CYW43 only. Console as in A1 |
| Steps | 1. Fetch CYW43 firmware. 2. Set SSID and key. 3. Build, flash, watch the console through DHCP. MQTT/TLS can fail later in this row if the broker is down; join and DHCP are the pass criteria here |
| Expected output | Console lines, in order: `CYW43 up`, `Wi-Fi associated`, `DHCP address ready`. Failure paths print `Join: ...` or `Wi-Fi join failed` |
| Capture | Serial log from reset through `DHCP address ready`. Logic analyzer on GP24/GP25/GP29 optional (gSPI) |
| Result | Date: ____  Join: ____  DHCP: ____  Notes: ____ |

### B2. MQTT over TLS without ATECC608B (Phase 2)

| Field | Value |
|---|---|
| Example / test | `examples/net_mqtt_tls_pico2w`. Host companions: `tests/tls_interop`, `tests/mqtt_interop` |
| Board | Pico 2 W |
| Parts | Group B plus Mosquitto on 8883 with a CA the board trusts |
| Wiring | On-board CYW43. Console as in A1. No ATECC608B on the I2C bus |
| Steps | 1. Put the real broker CA in `CA_PEM`. 2. Start Mosquitto TLS (`require_certificate false` is enough for this row). 3. Subscribe on 8883. 4. Flash and wait for three publishes. 5. Point the board at a broker whose certificate does not verify and confirm `TLS certificate rejected` |
| Expected output | After B1: `TCP connect: OK`, `TLS open: OK`, `MQTT connect: OK`, `publish N: OK` every 10 s. Bad certificate: `TLS certificate rejected` |
| Capture | Serial log of handshake and three publishes. Subscriber hex dump. Serial log of the rejection run |
| Result | Date: ____  TLS MQTT: ____  Bad cert rejected: ____  Notes: ____ |

### B3. MQTT over TLS with ATECC608B (Phase 2)

| Field | Value |
|---|---|
| Example / test | Host: `tests/atecc_host`, `tests/tls_se_host`. There is no `examples/` program that calls `Keel.Net.ATECC608B` or `Keel.Net.TLS.Use_Secure_Element`. `i2c_scan` (`examples/docs_pico2w`) can confirm the element answers at `16#60#` |
| Board | Pico 2 W |
| Parts | ATECC608B on I2C0, plus group B2 if a board TLS-SE program exists at run time |
| Wiring | I2C0: SDA GP4 (pin 6), SCL GP5 (pin 7) from `Keel.Boards.Pico_2_W`. STEMMA QT / Qwiic breakouts bring pull-ups; a bare element needs 4.7 kohm. Address `Keel.Net.ATECC608B.Default_Address` = `16#60#`, slot 0 |
| Steps | 1. Run `tests/atecc_host` and `tests/tls_se_host` on the host. 2. Wire the element, flash `i2c_scan` from `examples/docs_pico2w`, confirm `16#60#` answers. 3. If a board program that binds the secure element exists, run MQTT over TLS with `Secure_Element` set and an empty software `Client_Key`. 4. If no such board program exists, write that on the result line |
| Expected output | Host: ATECC wake token `04 11 33 43`, Sign fills 64 bytes, TLS handshake with the model signer. Board scan: address `16#60#` listed. Board TLS-SE (when a program exists): handshake succeeds, software key unused |
| Capture | Host test stdout. `i2c_scan` serial log. Logic analyzer on SDA/SCL for wake and Sign. TLS serial log if a board program is run |
| Result | Date: ____  Host: ____  I2C scan: ____  Board TLS-SE: ____  Notes: ____ |

### B4. CYW43 MQTT TLS soak (Phase 2)

| Field | Value |
|---|---|
| Example / test | `examples/net_mqtt_tls_pico2w` |
| Board | Pico 2 W |
| Parts | Same as B2 |
| Wiring | Same as B2 |
| Steps | Leave B2 running for 2 hours. Drop the AP for 30 s once. Confirm join, DHCP and MQTT resume |
| Expected output | Publishes continue; after the AP drop the console shows join and DHCP again, then MQTT |
| Capture | Full serial log and subscriber log |
| Result | Date: ____  Duration: ____  Recovered after AP drop: ____  Notes: ____ |

---

## Group C — Pico 2 W, microSD on SPI1

SPI1 display/SD pins from `Keel.Boards.Pico_2_W`: SCK GP10 (pin 14),
TX GP11 (pin 15), RX GP12 (pin 16). Card CS is GP17 in `sd_logger`
and in `v2_ch07_logger` (the display's CCS). GP17 is also W5500 CSn
in group A: do not leave both modules selected on GP17 at once.

### C1. `keel_fs` SD/FAT on the Pico 2 W (Phase 2)

| Field | Value |
|---|---|
| Example / test | `sd_logger` in `examples/docs_pico2w`. Book companion: `book/v2_ch07_logger`. Host: `tests/fs_host` |
| Board | Pico 2 W |
| Parts | FAT32 microSD, SPI wiring, console |
| Wiring | SCK GP10, MOSI GP11, MISO GP12, CS GP17, 3V3, GND. If the Adafruit display board is used, hold the TFT CS GP13 high as `v2_ch07_logger` does |
| Steps | 1. Format the card FAT32 on a PC (exFAT is not read). 2. Run `tests/fs_host` on the host. 3. Build `docs_pico2w`, flash `sd_logger`. 4. Let it write for 20 s, reset, confirm `LOG.CSV` on a PC |
| Expected output | Console: `card: OK, ...`, `mount: OK`, `line N: OK` once a second. `LOG.CSV` starts with `n,uptime_ms` |
| Capture | Serial log. Photo or copy of `LOG.CSV`. Logic analyzer on SPI1 optional |
| Result | Date: ____  Host `fs_host`: ____  Board: ____  Notes: ____ |

### C2. SD power-cut (Phase 2, storage)

| Field | Value |
|---|---|
| Example / test | `sd_logger` (`examples/docs_pico2w`). Host: `tests/fs_host` (power cut at every FAT block write) |
| Board | Pico 2 W |
| Parts | Same as C1 |
| Wiring | Same as C1 |
| Steps | Start `sd_logger`. Cut Pico 2 W power during a write. Power up, remount the card on a PC, run `fsck.fat` |
| Expected output | At most the line being written is lost (`sd_logger` syncs each line). The volume mounts. `fsck.fat` is clean or reports only that torn line |
| Capture | Serial log across the cut. `fsck.fat` output. Copy of `LOG.CSV` |
| Result | Date: ____  fsck: ____  Lost lines: ____  Notes: ____ |

---

## Group D — Key-value store in flash (both boards)

No extra module. The store uses the last flash sectors/pages, past
the program.

### D1. KV on the Pico 2 W (Phase 2)

| Field | Value |
|---|---|
| Example / test | `kv_settings` in `examples/docs_pico2w`. Book: `book/v2_ch07_logger`. Host: `tests/fs_host` |
| Board | Pico 2 W |
| Parts | Board and console only |
| Wiring | Console as in A1. Flash region: sectors 1022 and 1023 (`kv_settings.adb`) |
| Steps | Flash `kv_settings`, note the boot number, reset, confirm it increments. Repeat after a UF2 reflash of the same program |
| Expected output | First boot may print `mount: ... formatting`. Then `boot number N: OK` and `used ... of ... bytes`. After reset, N is one higher |
| Capture | Serial log of two boots and one reflash |
| Result | Date: ____  Survived reset: ____  Survived reflash: ____  Notes: ____ |

### D2. KV on the NUCLEO-G474RE (Phase 2)

| Field | Value |
|---|---|
| Example / test | `nucleo_settings` in `examples/docs_nucleo`. Book: `book/v2_ch07_logger_nucleo`. Host: `tests/fs_host` |
| Board | NUCLEO-G474RE |
| Parts | Board and ST-LINK console |
| Wiring | Console LPUART1 PA2/PA3 (`Keel.Boards.Nucleo_G474RE`). Flash region: pages 126 and 127 of bank 2 (`nucleo_settings.adb`) |
| Steps | Flash `nucleo_settings`, note `boot number`, reset, confirm it increments. Confirm `dual bank: TRUE` (or record FALSE and stop: the region assumes dual bank) |
| Expected output | `dual bank: TRUE`, then `boot number N: OK`, incrementing across reset |
| Capture | ST-LINK serial log of two boots |
| Result | Date: ____  Dual bank: ____  Survived reset: ____  Notes: ____ |

### D3. SD/FAT on the NUCLEO-G474RE (Phase 2)

| Field | Value |
|---|---|
| Example / test | `book/v2_ch07_logger_nucleo`. There is no `examples/docs_nucleo` SD program. Host FAT tests: `tests/fs_host` |
| Board | NUCLEO-G474RE |
| Parts | Board and console. An SD card is not usable on this SPI at 150 MHz |
| Wiring | SPI1 Arduino header if a card is attached for the record: SCK D13 (PA5), MISO D12 (PA6), MOSI D11 (PA7), CS D10 (PB6) from `Keel.Boards.Nucleo_G474RE`. LD2 shares PA5 with SCK |
| Steps | 1. Build and flash `v2_ch07_logger_nucleo`. 2. Confirm the sink reports that SPI1 cannot clock an SD card. 3. Run `tests/fs_host` for FAT on the host. 4. Do not treat a failed card mount as a surprise: SPI1 at 150 MHz divides by 256 at most, 586 kHz, above the card's 400 kHz start-up |
| Expected output | Logger lines go to the console (`console (no SD card)`). `sd` reports no card on this board |
| Capture | Serial log of the logger start and one `sd` command |
| Result | Date: ____  Matches the 400 kHz limit: ____  Host FAT: ____  Notes: ____ |

---

## Group E — NUCLEO-G474RE FDCAN1

FDCAN1 RX PA11 (CN10 pin 14), TX PA12 (CN10 pin 12). USB device uses
the same pins: a program can use CAN or USB, not both. Unplug any USB
breakout on PA11/PA12 before the transceiver is wired. Console stays
on the ST-LINK VCP (PA2/PA3).

### E1. FDCAN loopback (Phase 2)

| Field | Value |
|---|---|
| Example / test | `nucleo_can` in `examples/docs_nucleo`. Host: `tests/can_host` |
| Board | NUCLEO-G474RE |
| Parts | Board and console. Loopback needs no transceiver |
| Wiring | Nothing on PA11/PA12. No USB device breakout |
| Steps | Run `tests/can_host` on the host. Flash `nucleo_can` (internal loopback, 500 kbit/s, extended id `16#18FF_1234#`) |
| Expected output | `FDCAN1: OK`, then `frame, length 1, data N` and `send: OK, Error_Active` every 500 ms |
| Capture | Serial log of five frames |
| Result | Date: ____  Host `can_host`: ____  Loopback: ____  Notes: ____ |

### E2. G4 FDCAN telemetry on a real bus (Phase 2)

| Field | Value |
|---|---|
| Example / test | `book/v2_ch02_telemetry_bus_nucleo` (node 2, 125 kbit/s). Peer: `book/v2_ch02_telemetry_bus` on a Pico 2 W with MCP2515. HIL plan: `tests/hil/plans/v2_ch02.plan` (flash and start only). Host: `tests/can_host` |
| Board | NUCLEO-G474RE, plus Pico 2 W as the other node |
| Parts | 3.3 V CAN transceiver (SN65HVD230), twisted pair, 120 ohm at each end, MCP2515 module on the Pico 2 W |
| Wiring | NUCLEO: PA12 TX to transceiver D, PA11 RX from transceiver R, transceiver 3V3 from CN6 pin 4, GND CN6 pin 6 (`v2_ch02_telemetry_bus_nucleo` `can_port.adb`). Pico 2 W MCP2515 on SPI0: SCK GP18, SI GP19, SO GP20, CS GP17 (`mcp2515_can.adb` / Volume 2 Chapter 2). USB breakout on PA11/PA12 must be off |
| Steps | 1. Confirm no USB wiring on PA11/PA12. 2. Wire both nodes, terminate the bus. 3. Flash both book projects. 4. On each console, confirm telemetry and heartbeat frames. 5. Record HIL `v2_ch02.plan` only if the rig is in use |
| Expected output | Both nodes print received frames. Bus stays `Error_Active`. Unplugging one node is visible as missing heartbeats; bus-off recovery is `Restart` on the G4 |
| Capture | Both serial logs. Logic analyzer or CAN decoder on the pair (125 kbit/s). Note PA11/PA12 idle as USB if a USB cable is still attached |
| Result | Date: ____  USB clash checked: ____  Frames both ways: ____  Notes: ____ |

---

## Group F — Pico 2 W I2C scan (optional prelude to B3)

### F1. I2C0 scan

| Field | Value |
|---|---|
| Example / test | `i2c_scan` in `examples/docs_pico2w` |
| Board | Pico 2 W |
| Parts | Whatever I2C devices are on the bench (ATECC608B if present) |
| Wiring | SDA GP4, SCL GP5, 3V3, GND |
| Steps | Flash `i2c_scan`, list every address that answers |
| Expected output | A scan list. ATECC608B, if fitted, answers at `16#60#` |
| Capture | Serial log of the scan. Logic analyzer on SDA/SCL optional |
| Result | Date: ____  Addresses seen: ____  Notes: ____ |

---

## Group G — Phase 3, 4 and 6 placeholders

These rows have no program name yet. Fill the name when the program
lands in `examples/`, `tests/` or `book/`.

### G1. BLE spike on the CYW43439 (Phase 3)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future Pico 2 W BLE spike program, once it exists in the repo. `Keel.Boards.Pico_2_W.Has_BLE` is True. There is no BLE example today |
| Board | Pico 2 W |
| Parts | BLE peer (phone or adapter), console |
| Wiring | On-board CYW43 (GP23/GP24/GP25/GP29). Same as group B |
| Steps | Time-box the spike. Advertise or scan as the spike program defines. If the remaining work is more than one chapter, record fallback to Wi-Fi telemetry |
| Expected output | Peer sees the Pico 2 W, or the spike report recommends fallback |
| Capture | Serial log. Peer screenshot or `bluetoothctl`/`nRF Connect` log |
| Result | Date: ____  Program name (when known): ____  Proceed / fallback: ____  Notes: ____ |

### G2. Full BLE, if the spike proceeds (Phase 3)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future full BLE example for Volume 3, once it exists |
| Board | Pico 2 W |
| Parts | Same as G1 |
| Wiring | Same as G1 |
| Steps | Run the full example against a peer. Confirm the 1.0 BLE behaviour the chapter specifies |
| Expected output | As the future example's README will state |
| Capture | Serial log and peer log |
| Result | Date: ____  Program name: ____  Pass / fail: ____  Notes: ____ |

### G3. `keel_boot` A/B rollback, Pico 2 W (Phase 4)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future `keel_boot` A/B rollback test on the Pico 2 W. `keel_boot` is not in the tree yet. Host policy today: `Keel.OTA` in `keel_net`, proved in `tests/net_proof` |
| Board | Pico 2 W |
| Parts | Board, console, SWD or UF2 as the bootloader requires |
| Wiring | Console as in A1. Flash layout as `keel_boot` will document |
| Steps | Flash slot A, mark it good, install a bad slot B image, confirm rollback to A. Repeat with a good B and confirm the switch |
| Expected output | Bad B returns to A. Good B boots B |
| Capture | Serial log of both boots. Flash dump of slot headers if the bootloader prints them |
| Result | Date: ____  Program name: ____  Rollback: ____  Notes: ____ |

### G4. `keel_boot` A/B rollback, NUCLEO-G474RE (Phase 4)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future `keel_boot` A/B rollback test on the NUCLEO-G474RE |
| Board | NUCLEO-G474RE |
| Parts | Board, ST-LINK |
| Wiring | ST-LINK SWD and VCP |
| Steps | Same as G3 on this board |
| Expected output | Same as G3 |
| Capture | Serial log of both boots |
| Result | Date: ____  Program name: ____  Rollback: ____  Notes: ____ |

### G5. `keel_boot` power-cut, Pico 2 W (Phase 4)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future `keel_boot` power-cut test on the Pico 2 W |
| Board | Pico 2 W |
| Parts | Board, console, a way to cut 3V3 or VBUS mid-erase/program |
| Wiring | Console as in A1 |
| Steps | Cut power during slot write, during header update, and during rollback. After each cut, power up and confirm a bootable slot |
| Expected output | The board always boots a good image. A torn slot is not marked good |
| Capture | Serial log of each recovery boot |
| Result | Date: ____  Program name: ____  Cuts survived: ____  Notes: ____ |

### G6. `keel_boot` power-cut, NUCLEO-G474RE (Phase 4)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future `keel_boot` power-cut test on the NUCLEO-G474RE |
| Board | NUCLEO-G474RE |
| Parts | Board, ST-LINK, a way to cut the MCU supply mid-erase/program |
| Wiring | ST-LINK VCP |
| Steps | Same as G5 on this board |
| Expected output | Same as G5 |
| Capture | Serial log of each recovery boot |
| Result | Date: ____  Program name: ____  Cuts survived: ____  Notes: ____ |

### G7. Weather Node capstone, Pico 2 W (Phase 6)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future Volume 3 Chapter 6 Weather Node program for the Pico 2 W |
| Board | Pico 2 W |
| Parts | As the capstone chapter lists (sensors, radio, storage). Re-use groups B–D wiring where the chapter matches |
| Wiring | As the future program's README and `Keel.Boards.Pico_2_W` |
| Steps | Flash the capstone, confirm readings leave the board by the 1.0 path (Wi-Fi, and BLE if Phase 3 kept it), confirm a reset does not lose stored settings |
| Expected output | As the future program's README will state |
| Capture | Serial log, broker or BLE peer log, storage dump |
| Result | Date: ____  Program name: ____  Pass / fail: ____  Notes: ____ |

### G8. Weather Node capstone, NUCLEO-G474RE (Phase 6)

| Field | Value |
|---|---|
| Example / test | Placeholder: the future Volume 3 Chapter 6 Weather Node program for the NUCLEO-G474RE |
| Board | NUCLEO-G474RE |
| Parts | As the capstone chapter lists for this board |
| Wiring | As the future program's README and `Keel.Boards.Nucleo_G474RE`. Remember PA11/PA12 if the capstone uses CAN |
| Steps | Same as G7 on this board |
| Expected output | As the future program's README will state |
| Capture | Serial log and any network or CAN capture the chapter requires |
| Result | Date: ____  Program name: ____  Pass / fail: ____  Notes: ____ |

---

## Session batches

| Session | Groups | Leave wired |
|---|---|---|
| Pico 2 W Ethernet day | A1–A3, then A2 host | W5500 on SPI0 |
| Pico 2 W Wi-Fi day | B1, B2, B4; F1 and B3 if the ATECC608B is present | CYW43 (on-board); I2C0 if the element is fitted |
| Pico 2 W storage day | C1, C2, D1 | SD on SPI1; GP17 free of the W5500 |
| NUCLEO storage day | D2, D3 | ST-LINK only |
| NUCLEO CAN day | E1, E2 | FDCAN transceiver; USB breakout off PA11/PA12 |
| Soak evening | A3 and/or B4 | Same as the MQTT group |
| Phase 3 | G1, then G2 if proceeding | CYW43 |
| Phase 4 | G3–G6 | SWD / UF2 |
| Phase 6 | G7, G8 | As the capstone requires |
