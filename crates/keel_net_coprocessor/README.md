# keel_net_coprocessor: an ESP32 network coprocessor as a Keel.Net backend (experimental)

**Experimental.** It is not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and may change or be removed.

Part of phase 3 of
[docs/design/iot-networking.md](../../docs/design/iot-networking.md).
`Keel.Net.Coprocessor.Coprocessor_Handle` is a `Keel.Net.Backend` handle
on any `Keel.Device` SPI handle and a data-ready GPIO pin, so
`Keel.Net.Sockets`, `Keel.Net.TCP_Streams`, `Keel.Net.Resolvers` and
`Keel.Net.MQTT` run on it unchanged. TLS ends on the Ada MCU
(decision 7). The ESP32 firmware lives in a separate repository
(decision 10); this crate specifies the link and the command set.

The crate names no MCU. A Pico 2 W host, or a host built around an
ESP32-P4 or ESP32-S31, supplies the SPI handle and the pin.

| Package | What it is | SPARK |
|---|---|---|
| `Keel.Net.Coprocessor` | `Coprocessor_Handle (Bus, Ready)`: `Open` (Hello), `Close`, `Poll`, the backend's slot operations, Matter commands, `Provision_WiFi` | no (holds SPI and GPIO access values) |
| `Keel.Net.Coprocessor_Frames` | Frame encode/decode, CRC-16/CCITT-FALSE, COBS for a later UART transport | yes, proved |
| `Keel.Net.Coprocessor_Commands` | Fixed binary layouts of every command and event in section 8.4 | yes, proved |
| `Keel.Net.Coprocessor_Link` | Sequence numbers, bounded retries, timeouts, event Ack | yes, proved |

## Frame (section 8.3)

Little-endian. `SOF` is `16#A5#`, version 1, header 10 bytes, CRC over
bytes 1 .. 9+Length. `Max_Frame` is 256. Reserved flag bits must be
zero. SPI sends the frame unencoded; chip select bounds the
transaction (decision 6).

## Reliability

One request is outstanding. The reply echoes `Seq`. Unacknowledged
requests retry after 50 ms, at most three times. Events are
acknowledged by the MCU. A bad CRC, length, version or flags is
dropped and counted.

## Proof

The SPARK units are proved in `tests/net_proof` (level 2, no check
unproved).

## Tests

`tests/coprocessor_host` runs the codec, the link state machine and
the backend on a model of the SPI coprocessor, including CRC errors,
partial and truncated transfers, dropped replies, retries, timeouts
and a reset.

## Hardware

Not yet run on a physical ESP32 coprocessor or a Pico 2 W wired to
one. Host tests use the model only.
