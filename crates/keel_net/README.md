# keel_net: networking as a device handle (experimental)

**Experimental.** Not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and free to change or go.

This crate is phases 1 to 3 of the design in
[docs/design/iot-networking.md](../../docs/design/iot-networking.md):
networking as a device handle, with Keel's names (Open/Close,
Settings, `_Of` getters), status results instead of exceptions, no
heap, and a non-blocking `Poll`. Phase 2 adds MQTT 5.0 and the
minimal HTTP client. Phase 3 adds CoAP, OTA image checking and
provisioning. TLS is `keel_net_tls`; lwIP is `keel_net_lwip`; the
coprocessor backend is `keel_net_coprocessor`.

| Package | What it is | SPARK |
|---|---|---|
| `Keel.Net` | `Net_Handle` (Open, Close, Poll, `Is_Open`, `Settings_Of`, `Link_State_Of`, `Address_Of`), `Net_Status`, `Settings` (static or DHCP addressing), addresses and ports | yes |
| `Keel.Net.Backend` | What a backend provides (slots, connect, listen, close, state, byte and datagram movement) and what backends share: the slot table bound to the callers' buffers, and `Service`, which a backend's `Poll` calls | no (keeps access values to the callers' buffers) |
| `Keel.Net.Rings` | The byte ring each socket keeps in its caller's buffer | yes, proved |
| `Keel.Net.Sockets` | `TCP_Socket` (Open_TCP, Connect, Listen, Receive, Send, Close) and `UDP_Socket` (Open_UDP, Send_To, Receive_From, Close) | no |
| `Keel.Net.Stream` | `Stream_Handle`, the byte stream that plain TCP and TLS share (decision 4) | yes |
| `Keel.Net.TCP_Streams` | A TCP socket as a `Stream_Handle` | no |
| `Keel.CBOR` | CBOR (RFC 8949): a pull decoder (`Start`, `Next`, `Skip`, `Finished`) and an encoder (`Put_Unsigned`, `Put_Integer`, `Put_Bytes`, `Put_Text`, `Put_Array_Head`, `Put_Map_Head`, `Put_Tag`, `Put_Float`, ...) into a caller's array | yes, proved |
| `Keel.Net.DNS` | DNS messages (RFC 1035): `Build_Query` for an A record, `Parse_Response` | yes, proved |
| `Keel.Net.MQTT.Codec` | MQTT 3.1.1 packets: `Parse_Header` (Remaining Length, flags), `Build_Connect`, `Build_Publish`, `Build_Puback`, `Build_Subscribe`, `Build_Unsubscribe`, `Build_Empty` (PINGREQ, DISCONNECT), `Parse_Connack`, `Parse_Publish`, `Parse_Ack`, `Parse_Suback`, topic name and filter checks | yes, proved |
| `Keel.Net.MQTT` | An MQTT 3.1.1 or MQTT 5.0 client at QoS 0 and 1 over any `Stream_Handle`: `Connect`, `Publish`, `Subscribe`, `Unsubscribe`, `Disconnect`, `Step`, `Next`/`Release` (received messages as places in the client's buffer), `State_Of`, `Pending_Of`, `Request_Of` | yes, proved |
| `Keel.Net.MQTT.V5` | MQTT 5.0 packets and properties: `Parse_VBI`, `Parse_Properties`, `Build_Connect`, `Build_Publish`, `Build_Subscribe`, `Build_Unsubscribe`, and parsers for CONNACK, PUBLISH, PUBACK, SUBACK, UNSUBACK and DISCONNECT | yes, proved |
| `Keel.Net.HTTP` | A minimal HTTP/1.1 client: `Start` (GET, HEAD, POST), `Step`, `Next_Body`/`Release`, and parsers for the status line, headers and chunk sizes | yes, proved |
| `Keel.Net.CoAP` | A CoAP client (RFC 7252): confirmable GET/PUT, bounded retransmission, header parser | yes, proved |
| `Keel.OTA` | Image checking: version compare, signature policy, A/B slots, rollback | yes, proved |
| `Keel.Net.Provisioning` | Wi-Fi provisioning state machine; credentials stay in the machine | yes, proved |
| `Keel.Net.Resolvers` | A non-blocking lookup over UDP (`Start`, `Poll`, `Cancel`), with the caller's retry interval and tries | no |

Backends: `Keel.Net.Fake` in `keel_host` (host tests), the WIZnet
W5500 in `keel_net_w5500`, lwIP in `keel_net_lwip`, and the ESP32
coprocessor in `keel_net_coprocessor`. TLS is `keel_net_tls`. The
CYW43 glue is `keel_net_cyw43`.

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

## CBOR

`Keel.CBOR` reads untrusted bytes one data item at a time and never
indexes outside them: a string comes back as its place in the input
(`First` and a length), and `Next`'s contract proves the place is
inside it. The subset (design section 9.4):

- every major type: integers to 64 bits, byte and text strings,
  arrays, maps, tags, simple values, and half, single and double
  floats as their IEEE 754 bits;
- definite lengths only: an indefinite-length item gives
  `Not_Supported`, a stray "break" `Malformed`;
- additional information 28 to 30, a two-byte simple value below 32,
  and the other forms RFC 8949 section 3 calls not well-formed give
  `Malformed`;
- text must be UTF-8 (RFC 3629: no overlong forms, no surrogates),
  or `Invalid_Text`;
- at most `Max_Depth` (16) arrays and maps open, or `Too_Deep`; a
  count or length larger than the bytes left is `Truncated` at once,
  never trusted.

Duplicate map keys are the application's to check (RFC 8949 section
5.6). The encoder writes preferred serialization (section 4.1); a
`Put` that does not fit writes nothing and sets `Overflowed`, so a
message can be built with no check after each call.

```ada
Start (E);
Put_Map_Head (E, Out, 2);
Put_Text (E, Out, "t");  Put_Integer (E, Out, 2150);
Put_Text (E, Out, "id"); Put_Unsigned (E, Out, 7);
if not Overflowed (E) then  --  Out (0 .. Length_Of (E) - 1)
```

## DNS

`Keel.Net.DNS` builds one question (QTYPE A, QCLASS IN, recursion
desired) and takes the first A record of the answer. Names in a
response are skipped, never followed, so compression pointers cannot
loop. `Keel.Net.Resolvers` sends the query to the server's port 53
and takes only an answer from there with the query's Id. The caller
picks the Id (random, RFC 5452 section 9.2), the local port, the retry
interval and how many tries; a truncated answer is `Not_Supported`
(no DNS over TCP).

## MQTT

`Keel.Net.MQTT` follows the design's section 4.4 with phase 1's
limits (decision 9): MQTT 3.1.1 or MQTT 5.0 (`Version` discriminant),
QoS 0 and 1, and a clean session
(`Clean_Start => False` is `Not_Supported`). The client is sized by
its discriminants: `Rx_Size` is the largest packet it accepts,
`Tx_Size` its send queue, and `Max_Pending` how many QoS 1 publishes
may wait for PUBACK.

```ada
Client : Keel.Net.MQTT.Client (V_3_1_1, Rx_Size => 256, Tx_Size => 256,
                               Max_Pending => 4);
...
Connect (Client, Stream, "keel-pico2w", (Keep_Alive_S => 60, others => <>),
         Now, Stat);
loop
   Net.Poll (Now, Stat);
   Step (Client, Stream, Now, Stat);
   Next (Client, Topic_First, Topic_Last, First, Last, Found);
   if Found then
      ... Text_Of (Client, Topic_First, Topic_Last) ...
      Release (Client);
   end if;
end loop;
```

Nothing blocks. Each call queues its packet in the client's send
buffer and writes whatever the stream accepts. `Step` writes the rest,
reads, parses every whole packet up to the next PUBLISH for the
application, acknowledges QoS 1 messages, and sends PINGREQ when the
keep-alive interval has passed with nothing sent. If no CONNACK or
PINGRESP comes within the keep-alive interval, the result is
`Timeout`. The state machine enforces these rules:

- CONNACK first [MQTT-3.2.0-1];
- no session present on a clean session [MQTT-3.2.2-1];
- a PUBLISH with both QoS bits set closes the connection
  [MQTT-3.3.1-4];
- no DUP flag at QoS 0 [MQTT-3.3.1-2];
- packet identifiers are never 0 [MQTT-2.3.1-1];
- topic names carry no wildcards [MQTT-3.3.2-2];
- filters follow [MQTT-4.7.1-2] and [MQTT-4.7.1-3];
- strings are UTF-8 without U+0000 [MQTT-1.5.3-1], [MQTT-1.5.3-2];
- each kind of fixed header carries the flags Table 2.2 gives it.

A Remaining Length not in its shortest form, or longer than four
bytes, is refused. The decisions not in the design:

- **The stream goes with every call** instead of an `Attach` that
  keeps it, so the client holds no access value and stays in SPARK.
- **No will message or retransmission in phase 1.** A clean session
  resends nothing on reconnect ([MQTT-4.4.0-1] applies to saved
  sessions), so the pending table holds identifiers only.
- **One subscribe or unsubscribe at a time**, one filter each. Its
  outcome is `Request_Of`.
- **A packet larger than `Rx_Size`** fails the session with
  `No_Resources` (MQTT 3.1.1 has no maximum packet size to
  announce). A `V_5` client sends Maximum Packet Size = `Rx_Size`.

## HTTP

`Keel.Net.HTTP` is the minimal client of design section 2: GET, HEAD
and POST of a bounded body, one request at a time, `Connection:
close`. `Start` queues the request on a connected `Stream_Handle`;
`Step` writes it and parses the response. Body bytes are places in
the client's receive buffer (`Next_Body` / `Release`), like MQTT's
`Next`. Content-Length, chunked and until-close framing are
accepted; a 1xx is skipped and the final response is read. The
status line, headers and chunk sizes are also available as parsers
for tests.

## Proof

`tests/net_proof` proves `Keel.Net`, `Keel.Net.Rings` (the counts as
contracts: `Put` appends what fits, `Get` removes what it copies),
`Keel.Net.Stream`, `Keel.CBOR`, `Keel.Net.DNS`, `Keel.Net.MQTT.Codec`,
`Keel.Net.MQTT.V5`, `Keel.Net.MQTT`, `Keel.Net.HTTP`, `Keel.Net.CoAP`,
`Keel.OTA`, `Keel.Net.Provisioning` and the coprocessor SPARK units
with GNATprove at level 2, no check left unproved. Beyond the absence of run-time errors,
the parsers' contracts prove that every successful `Next` moves
forward (so `Skip` terminates), that a string's place lies inside
the input, that nesting never passes `Max_Depth`, and that the
encoder never writes past its output. For MQTT, the proved
properties are:

- the Remaining Length is decoded within four bytes and in its
  shortest form;
- every field parsed from a packet lies inside it, and every packet
  built fits the caller's array;
- the client's type invariant holds after every call: the receive and
  send counts stay within the buffers, a held message lies inside
  the held packet, and the stored times are valid clock values;
- packet identifiers are never 0.

The round trip from build to parse is tested, not proved.

## Tests

`tests/net_host` runs the sockets and the stream on `Keel.Net.Fake`:
connect, refuse, reset, orderly close after the last bytes, listen,
partial writes and reads limited by the caller's buffers, slots running
out and being reused, UDP datagrams whole, cut, or dropped when they
can never fit. It decodes every example in RFC 8949 Appendix A
(Table 6), prints each back in diagnostic notation and compares it with
the table, checks floats by value, encodes each again byte for byte,
and expects `Not_Supported` for the eleven indefinite-length ones. It
feeds malformed CBOR, too-deep nesting and 20,000 random inputs (with
every contract checked at run time), builds and parses DNS messages,
and runs lookups on the fake: answer, a spoofed source ignored, retry,
timeout. For MQTT, it covers:

- the codec's bytes against the standard, including Table 2.4's
  Remaining Length edges;
- the client's states, acknowledgements, keep-alive, partial writes
  and reads, and the protocol errors above, on an in-memory stream;
- a session over `Keel.Net.Fake`;
- 20,000 random packets.

`tests/mqtt_interop` starts a Mosquitto broker on a free loopback
port and runs two MQTT 3.1.1 clients, then two MQTT 5.0 clients:
connect, subscribe at QoS 1, publish at QoS 0 and 1, receive both
at their QoS, stay connected on keep-alive pings, unsubscribe,
disconnect. Without a `mosquitto` executable it says so and passes.
CI installs Mosquitto.

`tests/http_interop` starts Python's `http.server` on a free
loopback port and GETs a small file (200) and a missing path (404).
Without `python3` it says so and passes.

## References

- RFC 8949, *Concise Binary Object Representation (CBOR)*.
  <https://www.rfc-editor.org/rfc/rfc8949>
- RFC 3629, *UTF-8*. <https://www.rfc-editor.org/rfc/rfc3629>
- OASIS, *MQTT Version 3.1.1* (2014).
  <https://docs.oasis-open.org/mqtt/mqtt/v3.1.1/os/mqtt-v3.1.1-os.html>
- Eclipse Mosquitto. <https://mosquitto.org/>
- RFC 1035, *Domain Names: Implementation and Specification*.
  <https://www.rfc-editor.org/rfc/rfc1035>
- RFC 5452, *Measures for Making DNS More Resilient against Forged
  Answers*. <https://www.rfc-editor.org/rfc/rfc5452>

- WIZnet, *W5500 Datasheet* v1.1.0 (eight hardware sockets).
  <https://docs.wiznet.io/img/products/w5500/W5500_ds_v110e.pdf>
- RFC 768, *User Datagram Protocol*; RFC 791, *Internet Protocol*.
  <https://www.rfc-editor.org/rfc/rfc768>,
  <https://www.rfc-editor.org/rfc/rfc791>
