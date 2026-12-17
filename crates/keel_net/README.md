# keel_net: networking as a device handle (experimental)

**Experimental.** Not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and free to change or go.

This crate is phase 1 of the design in
[docs/design/iot-networking.md](../../docs/design/iot-networking.md):
networking as a device handle, with Keel's names (Open/Close,
Settings, `_Of` getters), status results instead of exceptions, no
heap, and a non-blocking `Poll`.

| Package | What it is | SPARK |
|---|---|---|
| `Keel.Net` | `Net_Handle` (Open, Close, Poll, `Is_Open`, `Settings_Of`, `Link_State_Of`, `Address_Of`), `Net_Status`, `Settings` (static or DHCP addressing), addresses and ports | yes |
| `Keel.Net.Backend` | What a backend provides (slots, connect, listen, close, state, byte and datagram movement) and what backends share: the slot table bound to the callers' buffers, and `Service`, which a backend's `Poll` calls | no (keeps access values to the callers' buffers) |
| `Keel.Net.Rings` | The byte ring each socket keeps in its caller's buffer | yes, proved |
| `Keel.Net.Sockets` | `TCP_Socket` (Open_TCP, Connect, Listen, Receive, Send, Close) and `UDP_Socket` (Open_UDP, Send_To, Receive_From, Close) | no |
| `Keel.Net.Stream` | `Stream_Handle`, the byte stream that plain TCP and TLS share (decision 4) | yes |
| `Keel.Net.TCP_Streams` | A TCP socket as a `Stream_Handle` | no |

Backends: `Keel.Net.Fake` in `keel_host` (host tests), and the WIZnet
W5500 in `keel_net_w5500`. lwIP on the Pico 2 W's CYW43439 and TLS
are phase 2.

## Status

`Keel.Net.Net_Status` starts with `Keel.Device.Status`'s seven values
in the same order (`To_Net_Status` converts by name), then adds
`Would_Block`, `Timeout`, `Not_Connected`, `Connection_Refused`,
`Connection_Closed`, `Connection_Reset`, `Unreachable`,
`No_Resources`, `Name_Not_Resolved`, `Protocol_Error` and
`Security_Error` (decision 2). `Keel.Device.Status` is unchanged.

## Buffers

Each socket's receive and send buffers belong to the caller (decision
3), declared at library level and passed to `Open_TCP` or `Open_UDP`
as a `Buffer_Access`; the socket uses them until `Close`. `Poll` is the
only time a backend fills a receive buffer or empties a send buffer. A
UDP buffer holds whole datagrams, each behind an 8-byte header
(length, address, port).

```ada
Rx, Tx : aliased Keel.Net.Byte_Array := [0 .. 1023 => 0];
...
Keel.Net.Sockets.Open_TCP (Net, Socket, Rx'Access, Tx'Access, Stat);
Keel.Net.Sockets.Connect (Net, Socket, Broker, 1883, Stat);
loop
   Net.Poll (Keel.Time.Bare.Clock, Stat);
   ...
end loop;
```

## Choices made in phase 1

- **Sockets take the network handle on every call** (`Receive (Net,
  Socket, ...)`), so a socket is only a slot number (section 4.2 of the
  design). The design's sketch had `Max_TCP` and `Max_UDP` as generic
  parameters; here every backend has at most eight slots
  (`Keel.Net.Backend.Max_Slots`, the W5500's eight sockets) and the
  package is not generic.
- **Got and Sent count bytes** from `Data'First` instead of a `Last`
  index, so a buffer indexed from 0 works when nothing was read.
- **Slot_State gives a reason** with `Failed` (`Connection_Refused`,
  `Connection_Reset`, `Timeout`) and takes the handle `in out`, because
  asking the W5500 is a bus transfer.
- **DHCP** is not in phase 1: a backend without a DHCP client answers
  `Open` with `Not_Supported` for it. The fake simulates a lease.
- **Byte_Array** is indexed by `Buffer_Index` (`0 .. 2**30 - 1`), so
  every array's `Length` is a `Natural` and the proofs need no special
  case.

## Proof

`tests/net_proof` proves `Keel.Net`, `Keel.Net.Rings` (the counts as
contracts: `Put` appends what fits, `Get` removes what it copies) and
`Keel.Net.Stream` with GNATprove at level 2, no check left unproved.

## Tests

`tests/net_host` runs the sockets and the stream on `Keel.Net.Fake`:
connect, refuse, reset, orderly close after the last bytes, listen,
partial writes and reads limited by the caller's buffers, slots running
out and being reused, UDP datagrams whole, cut, or dropped when they
can never fit.

## References

- WIZnet, *W5500 Datasheet* v1.1.0 (eight hardware sockets).
  <https://docs.wiznet.io/img/products/w5500/W5500_ds_v110e.pdf>
- RFC 768, *User Datagram Protocol*; RFC 791, *Internet Protocol*.
  <https://www.rfc-editor.org/rfc/rfc768>,
  <https://www.rfc-editor.org/rfc/rfc791>
