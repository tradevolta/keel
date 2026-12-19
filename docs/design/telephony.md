# Design: Keel UART telephony and SIM7600G-H

* Status: phase 1 complete on the host: transport-neutral UART core,
  scripted UART tests and proved pure modules.
* Scope: SIM ready, network registration, signal quality, bounded AT
  commands and unsolicited results. SMS, GNSS, voice and cellular data
  have separate slices below.
* Module: SIM7600G-H with a directly wired UART. Host: ESP32-P4.
* Repository design document, not book text.

## Hardware boundary

The modem needs a stable supply and its own power/reset control. The
Waveshare SIM7600G-H 4G HAT (B) has a USB connector and USB hub, not a
directly exposed UART header. Its wiki documents `/dev/ttyUSB2` and
115200 baud for AT control ([Waveshare HAT B][hatb]). A UART breakout
or a different HAT with jumperable UART pins is required for this
design. The exact board's supply, signal levels, jumper settings and
baud rate need to be checked before wiring.

SIM7600 modules normally use 115200 baud, 8N1, no flow control for
the UART application interface. Keel's bus owns the UART settings;
the modem handle does not change them. Auto-baud behaviour depends on
the module configuration. A received `RDY` result after the modem is
already powered is useful for resynchronization; do not send long
probe commands at an assumed baud rate until the module responds to
`AT`.

The ESP32-P4 is a later adapter target. Keel currently has no P4 HAL,
timer, interrupt or UART port. The UART core below has no dependency
on that work, so host tests do not wait for hardware bring-up.

## Layers and ownership

```text
Application
  Submit / Step / Take_Result / Reading_Of / Next_URC
Keel.Device.Modem
  bounded command queue, timeout, echo, URC dispatch
Keel.Telephony
  SIM/network parsing, readings, signal conversion
Keel.Telephony.Line_Reader
  CR/LF framing and overflow recovery
Transport signature
  nonblocking Write(Text, Sent, Stat)
  nonblocking Read(Text, Last, Stat)
Backend
  host scripted modem, real UART adapter, later P4 adapter
```

`Keel.Device.Modem` is a generic package. Its parameters are buffer
sizes and three transport operations: `Write`, `Read`, and `Is_Open`.
The application opens the UART and powers the modem first, then opens
the handle. The handle never opens a chip or GPIO. This keeps bus
settings and power sequencing in the board adapter.

The real UART adapter drains an interrupt/DMA ring through its
nonblocking `Read`. Its `Write` hands characters to the UART's
nonblocking path or a transmit ring. Interrupt handlers only move
bytes and publish counts. They never parse AT lines. On a two-core
design, each direction uses the proved SPSC ring and its memory
barriers; the AT engine belongs to one consumer task.

`Open` enqueues `AT`, `ATE0`, `AT+CPIN?`, `AT+CREG?`, `AT+CGREG?` and
`AT+CSQ`. There is one active command and one completed result at a
time. The caller takes a result before the next queued command is
sent. The handle never overwrites an unread result. No command waits
for its answer inside a procedure.

## Status and state

```ada
type Status is
  (Ok, In_Use, Not_Open, Not_Supported, Invalid_Config, Io_Error,
   Not_Ready, Timeout, Would_Block, Busy, No_Resources, Overflow,
   Malformed_Response, Modem_Error, SIM_Not_Ready, Not_Registered,
   Failed);

type Modem_State is (Closed, Probing, SIM_Ready, Registered, Failed);
type SIM_State is (Unknown, Ready, Missing, Locked);
type Network_State is (Unknown, Searching, Home, Roaming, Denied);
```

The first seven status literals match `Keel.Device.Status` in the same
order. A backend can map an I/O failure to `Io_Error` without copying
a new status hierarchy. AT error numbers stay in the result; a final
`+CME ERROR: 10` is not mistaken for a network registration result.

A modem with no SIM can have an absent `+CGREG` registration. Packet
registration, not circuit registration, decides `Registered`.
`+CREG` is still tracked for voice-capable modules. Home and roaming
both count as registered. Registration must be explicitly observed;
absence of an error is not registration.

`+CSQ` stores the raw 0 to 31 level, with 99 meaning unknown. The
reading exposes RSSI in dBm as `-113 + 2 * Level`. It does not claim
an accuracy better than the modem reports.

## Implemented API

`Keel.Telephony` supplies the status values, `Reading`, SIM/network
parsers and `Parse_Number`. `Keel.Telephony.Line_Reader` is generic
over the line capacity. `Keel.Telephony.AT_Syntax` validates commands,
extracts a bounded command tag and classifies known URCs. These are
pure SPARK packages, with no transport or clock dependency.

`Keel.Device.Modem` is the generic polled engine. Its nonblocking
callbacks are:

```ada
procedure Write
  (Text : String; Sent : out Natural; Stat : out Status);
procedure Read
  (Text : out String; Last : out Natural; Stat : out Status);
function Is_Open return Boolean;
```

The caller uses `Open`, `Submit`, `Step`, `Take_Result` and
`Next_URC`; `Reading_Of` exposes SIM, circuit/packet registration and
signal state. `Command_Result` reports the final outcome, purpose,
error number, information length and overflow. `Counts_Of` exposes
received, sent, line, dropped, timeout, error and dropped-URC counts.
Results and received lines are copied into caller-owned buffers.

`Keel.Telephony.SIM7600` instantiates this engine for the selected
UART module. Its default capacities are:

| Buffer or limit | Default |
| --- | ---: |
| Command, including `AT` | 96 characters |
| Generic command-buffer ceiling | 128 characters |
| Line | 256 characters |
| Result information | 512 characters |
| Pending commands | 8 |
| Pending URCs | 8 |
| Command tag | 16 characters |
| Transmit buffer, including CR | 129 characters |
| Received bytes processed per `Step` | 128 |
| Command timeout | 2000 ms |

`Command_Purpose` selects parsing for SIM, circuit registration,
packet registration and signal quality. It also names Probe, Echo_Off,
Identity, Manufacturer, Revision and IMEI purposes, but those latter
identity purposes currently return raw information, not device
objects. Vendor commands can use `User`. A custom backend may
instantiate the generic engine with smaller capacities, subject to
the compile-time bounds and room for the six probes.

`Keel.Telephony.Fake_Transport` in `keel_host` provides a scripted
4096-byte UART, configurable read/write chunks and transport errors.
It is a singleton, not tasking-safe, and is for host tests only.

## AT framing and safety

`Keel.Telephony.Line_Reader` accepts characters one at a time. It
recognizes CR, LF and CR LF, limits each line, and drops an oversized
line through its terminator. It then resumes at the next line. A
zero length line is blank, not an empty information field.

Commands must start with `AT`, be at most `Max_Command` characters,
and contain printable ASCII only. CR and LF are rejected. Echoing
compares the received line with the exact command that was sent.
Arguments for SMS bodies or APNs will have their own quoting and
length rules; concatenating untrusted text into an AT command is not
allowed.

`AT`, `ATE`, `+CME ERROR` and `+CMS ERROR` use the V.250 and 27.007
line forms. SIM and registration parsing are bounded numeric parsers,
not `Natural'Value` over a slice. Unknown lines are retained in the
bounded URC/result storage rather than being interpreted as success.
The engine recognizes `>` at a line boundary and completes the active
command with `Not_Supported`; phase 1 does not enter text-entry mode.
Known SMS-index and call lines are classified as URCs but do not
enable SMS or voice operations.

## Timeouts and recovery

Each command has a caller-supplied deadline in milliseconds. `Step`
receives the monotonic time from `Keel.Time`. When a deadline passes,
the result is `Timeout` and the modem state is `Failed`. Late replies
cannot complete that timed-out command.

Commands are not retried automatically. Blind retries of non-idempotent
commands, such as SMS transmission, can duplicate an operation. A
higher layer may retry only a command whose effect is known to be safe.
After a timeout, close the handle, synchronize with a short `AT` probe,
and open it again if the modem responds. A hardware reset is a board
policy, not a hidden modem-driver action.

Timeout, transport failure and modem power-down place the handle in
`Failed` and discard queued work. The application must close and open
it again after the underlying transport or power problem is resolved.
In contrast, a malformed SIM, registration or signal reply completes
the command with `Malformed_Response` and `Rejected`, preserves the
previous valid reading and does not permanently fail the modem.
An oversized information line or result reports `Overflow`/`Too_Long`;
the line framer resumes at the next line. The engine drains the
remainder of that result through its final code, so a late `OK` or
`ERROR` cannot complete the next command. Genuine unsolicited results
still update the readings during that interval. Collected text longer
than the parsers' 256-character input bound is rejected before parsing,
including for custom engines with a larger information buffer.
An oversized idle line is queued as an empty URC with `Overflow` set.
A full URC queue retains the oldest entries and drops the newest, with
counters for diagnostics.

## Memory and proof boundaries

Every queue entry, line and result is statically sized by the generic
parameters. No heap, exceptions, tasking or RTOS is required. The
application takes results into caller-owned arrays; internal buffers
are never handed out as pointers.

Six pure files are in SPARK: `Keel.Telephony`,
`Keel.Telephony.Line_Reader`, `Keel.Telephony.AT_Syntax` and the
already-proved `Keel.AT_Replies`, including the generic framer
instantiated at capacity 256. `tests/telephony_proof` runs the pinned
GNATprove 16.1.0 at level 2. The completed run proves all **221**
checks, with no unproved checks and no `pragma Assume` statements.
This establishes absence of run-time errors in those units and their
stated contracts: bounded indices and numeric values, valid parsing
outputs, bounded tag extraction and framer output, and no registration
state from an invalid registration line. It is not a proof of the
command engine's full behavioral model.

The generic engine and its backend callbacks use `SPARK_Mode => Off`.
Their state transitions and wire-level behavior are tested, not
proved. Hardware timing, board power sequencing, USB/P4 drivers and
GNSS/NMEA are not proof targets in this slice.

## Host validation and CI

`tests/telephony_host` contains **354 passing checks**. It exercises
numeric/SIM/registration/signal parsing, command validation and tags,
CR/LF framing, oversized-line recovery, status compatibility, all six
open probes, echoed and non-echoed replies, SIM removal/recovery,
asynchronous registration during a command, queued commands, full
queues, malformed-control-reply recovery, ordinary and numbered AT
errors, timeouts and late replies, modem power-down, transport I/O
faults, oversized result information, full URC queues, one-byte
partial reads and writes, and reading a failed handle after reopening.
It also covers one-field registration notices, quoted location fields,
CRLF frame counts, caller slices beyond index 256, discarded late
final codes and collected text beyond 256 characters on a wider
custom engine.

CI discovers the new crate and both test projects automatically:
`tools/ci-build` builds the host executable and runs its checks, and
runs `tests/telephony_proof` through its GNATprove dependency. The
generic proof project's source list is intentionally limited to the
pure modules above. Full-repository proof-report validation remains
an upstream CI check; it requires the other proof projects' logs too.

## Module profile

`Keel.Telephony.SIM7600` is a generic package parameterized by the
three transport callbacks; it is not a global transport singleton.
The UART backend supplies the callbacks and owns bus settings. The
profile's commands are 27.007 control commands; no vendor NDIS dial
command is needed for the first slice.

Later SMS will use 27.005 text mode with bounded storage and explicit
indexed reads. A prompt or full storage is a visible status, not a
retry loop. PDU support comes after text mode. GNSS uses SIM7600
`AT+CGPS=1`, `AT+CGPSINFO` and `AT+CGPS=0`, not the Quectel commands
used by the EM060K family ([Waveshare HAT B][hatb]).

Voice and UART cellular data are separate. Voice needs audio routing,
call state and a legal emergency-call policy. UART data normally needs
PPP; the SIM7600's USB NDIS mode does not provide IP packets inside an
AT command stream. A later PPP backend can produce a link for
`Keel.Net.Link`, but that is not part of this UART control slice.

## Delivery phases

| Phase | Contents | Acceptance |
| --- | --- | --- |
| 1 | UART handle, pure parsers, scripted modem, host tests | Complete: 354 host checks pass; 221 pure-layer proof checks proved |
| 2 | Real UART adapter and SIM7600 board wiring | Probe, SIM, registration and signal on the actual module |
| 3 | SMS text storage and indexed reads | Bounded send/receive tests with fake and real SIM |
| 4 | GNSS NMEA and position readings | Valid/invalid NMEA, antenna and fix timing |
| 5 | PPP over UART, optional `Keel.Net.Link` backend | IP traffic survives injected loss and disconnects |
| 6 | P4 adapter and optional voice/audio | P4 HAL/UART verified first; voice has its own safety design |

This patch completes phase 1 only. There is no real UART adapter or
SIM7600 hardware validation yet, no P4 HAL/UART backend, and no SMS
send/read, GNSS, PPP/data or voice implementation. Declared URC kinds
are syntax classification, not those features.

## References

- [Waveshare SIM7600G-H HAT B][hatb]: USB interface, AT and GNSS
  examples, default USB serial baud, power and audio features.
- [SIM7500/SIM7600 AT manual][manual]: command syntax, final results,
  registration and SMS behaviour. Use the manual matching the actual
  module firmware before enabling vendor-specific commands.
- [ITU-T V.250][v250]: AT command syntax and result framing.
- [3GPP TS 27.007][27007]: modem registration, SIM and signal status.

[hatb]: https://www.waveshare.com/wiki/SIM7600G-H_4G_HAT_(B)
[manual]: https://www.kincony.com/images/SIM7600/SIM7500_SIM7600_Series_AT_Command_Manual_V2.00.pdf
[v250]: https://www.itu.int/rec/T-REC-V.250
[27007]: https://www.3gpp.org/ftp/Specs/archive/27_series/27.007/
