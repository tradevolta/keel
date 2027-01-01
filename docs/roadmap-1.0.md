# Keel 1.0 roadmap

Keel 1.0 is the API freeze at Volume 3, Chapter 6 of *Bare Metal to
Cloud with Ada* (the Weather Node capstone). This page is the Phase 1
baseline: what 1.0 is, the seven phases that get there, the decisions
already made, the decisions still open, and the tracks that start
after 1.0.

The latest release tag is `v0.8.0` (Volume 2, Chapter 9). `main` has
moved on: Volume 3, Chapter 1 (`keel_boards`) and the Volume 3
networking and storage stack are merged. Networking examples are
built by CI and have not yet been run on hardware.

Book-facing APIs (`Keel.GPIO`, `Keel.Bus`, `Keel.Status`) take
additions only. Experimental crates (`keel_net*`, `keel_device*`)
stay outside the freeze until Vincent decides otherwise (see
[Open decisions](#open-decisions)).

## Definition of 1.0

| Item | 1.0 |
|---|---|
| Freeze point | Volume 3, Chapter 6, Weather Node capstone |
| Boards | Raspberry Pi Pico 2 W (RP2350) and ST NUCLEO-G474RE (STM32G4) |
| On the way | Volume 3, Chapter 5 (bootloaders and OTA), tagged `v0.9.0` |
| BLE | CYW43439 BLE stays in 1.0, after a time-boxed spike; fallback is Wi-Fi telemetry if the spike shows more than one chapter of work |
| Out of 1.0 (1.x) | Robotics and motion; industrial features (RS-485/Modbus, CAN FD, STM32G4 ADC, steppers, FOC) |
| Coprocessor / Matter | Recommendation: 1.x (still open) |
| Tags and Alire | `v0.9.0`, `v1.0.0` and Alire publishing each need Vincent's explicit go |

## Seven phases

Each phase has exit criteria. A later phase does not start until the
previous phase's criteria are met, except where a decision record
says otherwise (the BLE spike is time-boxed and may fall back).

### Phase 1 — Baseline, backlog and bench plan

Record the 1.0 definition, the decision log, the stale-doc fixes, and
a bench checklist that names only programs that exist in the repo.

**Exit criteria**

- This roadmap is in `docs/roadmap-1.0.md` and linked from `README.md`
  and the guide index.
- `docs/bench/keel-1.0-bench-checklist.md` covers every Phase 2, 3, 4
  and 6 bench run, grouped by wiring.
- Root `README.md`, `crates/README.md` and any other README whose
  status the repo contradicts match the tree: latest tag `v0.8.0`,
  `keel_boards` present, `keel_boot` planned for Volume 3 Chapter 5 /
  `v0.9.0`, networking examples built and not yet run on hardware.
- No API or code change. No tag, release or Alire publish.

### Phase 2 — Hardware verification of the merged networking and storage stack

Run the existing networking and storage programs on the two boards.
Host tests already pass; this phase is the first time the merged
stack is asked to work on a wire, a radio, a card or a flash region.

**Exit criteria**

- Every Phase 2 row in the bench checklist has a filled result line.
- W5500 MQTT on the Pico 2 W (`examples/net_mqtt_w5500_pico2w`)
  publishes to a broker.
- CYW43 Wi-Fi join and DHCP, then MQTT over TLS without a secure
  element (`examples/net_mqtt_tls_pico2w`), succeed on the Pico 2 W.
- MQTT over TLS with an ATECC608B is run if Vincent has the part;
  otherwise the result line records that the part is absent. Host
  coverage remains `tests/atecc_host` and `tests/tls_se_host`.
- DNS: host test `tests/net_host` still passes. A board DNS lookup
  is recorded against whatever program exists at the time of the
  run; as of this writing no `examples/` program calls
  `Keel.Net.Resolvers`.
- `keel_fs` KV on both boards (`kv_settings`, `nucleo_settings`).
- SD/FAT on the Pico 2 W (`sd_logger`). On the NUCLEO-G474RE the
  result line records the SPI1 400 kHz limit (`v2_ch07_logger_nucleo`
  logs to the console).
- G4 FDCAN telemetry (`nucleo_can` in loopback, then
  `v2_ch02_telemetry_bus_nucleo` on a transceiver). PA11/PA12 are
  shared with USB.
- Soak runs of the MQTT examples complete without a stuck session.
- Failures are filed; they do not silently drop a 1.0 feature.

### Phase 3 — BLE spike, then full BLE

Time-box a CYW43439 BLE spike on the Pico 2 W. If the spike shows
that BLE is more than one chapter of work, 1.0 falls back (for
example Wi-Fi telemetry) and BLE moves to 1.x.

**Exit criteria**

- The spike has a written result: proceed, or fall back, with the
  evidence (what was built, what a peer saw, how much work remains).
- If proceeding: a BLE example exists in the repo, has been run on
  the Pico 2 W, and the bench checklist's BLE placeholder is filled
  with that example's real name.
- If falling back: the decision is added to the record below, and
  1.0 documentation names the fallback.

### Phase 4 — `keel_boot` and OTA, tagged `v0.9.0` on both boards

The planned crate `keel_boot` is the Volume 3, Chapter 5 bootloader
for the Pico 2 W (RP2350) and the NUCLEO-G474RE (STM32G4). OTA image
checking already lives in `Keel.OTA` (`keel_net`); the bootloader
and slot switching are this phase.

**Exit criteria**

- `keel_boot` builds for both boards.
- A/B rollback and power-cut tests from the bench checklist pass on
  both boards (the checklist names those runs by description until
  the programs exist).
- Volume 3, Chapter 5 is complete.
- Tag `v0.9.0` is created only after Vincent's explicit go.

### Phase 5 — Hardening, API review, fuzzing

Harden the parsers of untrusted input and review the 1.0 API.

**Exit criteria**

- Coverage-guided fuzzing of the CBOR, MQTT, CoAP, HTTP, DNS,
  manifest and link-frame decoders, with a corpus of valid messages.
  Every crash or sanitizer finding is a regression test.
- Proof projects for those units still report 0 unproved checks.
- API review of the book-facing packages: additions only for
  `Keel.GPIO`, `Keel.Bus` and `Keel.Status`.
- Decision recorded on whether `keel_net*` and `keel_device*` are
  promoted into the frozen 1.0 API.

### Phase 6 — Weather Node capstone, `v1.0.0`, on both boards

Volume 3, Chapter 6. The capstone runs on the Pico 2 W and the
NUCLEO-G474RE.

**Exit criteria**

- The Weather Node program exists in the repo and has been run on
  both boards (the bench checklist's capstone placeholder is filled
  with that program's real name).
- Phase 2 hardware results for the radios, storage and (if kept)
  BLE that the capstone uses are still valid, or have been re-run.
- Tag `v1.0.0` is created only after Vincent's explicit go.

### Phase 7 — Release and publishing

Gated on Vincent's go. This phase does not start from a green CI
run alone.

**Exit criteria**

- Vincent has given an explicit go for the `v1.0.0` tag.
- Vincent has given an explicit go for Alire publishing, separately
  if he wants the tag without the publish.
- Release notes name the freeze, the boards, and any 1.0 fallback
  (BLE or otherwise).
- No force-push of release tags.

## Decision record

| Date | Decision | Source |
|---|---|---|
| 17 December 2026 | Networking design questions 1–10 decided (design docs in `docs/design/`, separate `Net_Status`, caller-owned buffers, shared stream, binary coprocessor payloads, SPI first, TLS ends on the Ada MCU, mbedTLS 3.6 LTS, MQTT QoS 0 and 1, coprocessor firmware in a separate repo) | Vincent; `docs/design/iot-networking.md` section 15 |
| 31 December 2026 | Keel 1.0 plan approved | Vincent |
| 31 December 2026 | Keel 1.0 = API freeze at Volume 3 Chapter 6 (Weather Node capstone). Volume 3 Chapter 5 (bootloaders and OTA) is tagged `v0.9.0` on the way. Robotics/motion and industrial features (RS-485/Modbus, CAN FD, STM32G4 ADC, steppers, FOC) are 1.x | Vincent, decision 1 |
| 31 December 2026 | BLE on the CYW43439 stays in 1.0 via a time-boxed spike first, with a fallback (e.g. Wi-Fi telemetry) if it is more than one chapter of work | Vincent, decision 2 |
| 31 December 2026 | PRs #1 and #4 are closed as superseded (already done). PR #17 (`keel_telephony`) stays on Vincent's own branch and is not part of this work | Vincent, decision 3 |
| 31 December 2026 | The bootloader (new crate `keel_boot`) targets both the Pico 2 W (RP2350) and the NUCLEO-G474RE (STM32G4) for `v0.9.0` | Vincent, decision 4 |
| 1 January 2027 | Confirmed: 1. yes (1.0 = Vol 3 Ch 6 freeze); 2. try the BLE spike; 3. yes (PRs #1 and #4 superseded); 5. bootloader on both boards | Vincent |

## Open decisions

These stay open. This roadmap does not decide them.

| Decision | Notes |
|---|---|
| Which bench parts Vincent has | W5500, ATECC608B, SD card, CAN transceivers, ESP32 coprocessor. Phase 2 result lines record absence rather than skipping the row. |
| Whether to enable the `hil` workflow in CI | `.github/workflows/hil.yml` runs only when the repository variable `KEEL_RIG` is `on`. |
| Whether `keel_net*` and `keel_device*` are promoted into the frozen 1.0 API | Those crates currently describe themselves as experimental and outside the freeze. |
| Whether ESP32 coprocessor hardware / Matter is 1.0 or 1.x | Recommendation: 1.x. |
| Tagging `v0.9.0` / `v1.0.0` and Alire publishing | Each needs Vincent's explicit go. |
| Post-1.0 port order | H7 on Vincent's STM32H747 board, then ESP32-P4, then ESP32-S31. |

## Post-1.0 tracks

These start after the 1.0 freeze. Order among tracks is not decided
here, except the port order above, which itself is still open.

| Track | What it covers |
|---|---|
| Portability | After 1.0: H7 on the STM32H747 board, then ESP32-P4, then ESP32-S31 |
| Coprocessor firmware and Matter | ESP32 firmware in a separate repository; Matter through the coprocessor link already specified in `keel_net_coprocessor`. Recommendation: 1.x |
| Networking phase 4 | Selective native ports from `docs/design/iot-networking.md` section 14 (Matter TLV and data model in SPARK; much later, maybe a minimal native IPv6/UDP stack) |
| Industrial | RS-485/Modbus, CAN FD, STM32G4 ADC |
| Motion and robotics | Steppers, FOC, and the rest of the motion work already previewed in Volume 2 |
| Dev boards | Extra boards beyond the Pico 2 W and the NUCLEO-G474RE |

## Related documents

- Bench runs: [docs/bench/keel-1.0-bench-checklist.md](bench/keel-1.0-bench-checklist.md)
- Networking design: [docs/design/iot-networking.md](design/iot-networking.md)
- Monorepo ADR: [docs/adr/0001-monorepo-of-alire-crates.md](adr/0001-monorepo-of-alire-crates.md)
