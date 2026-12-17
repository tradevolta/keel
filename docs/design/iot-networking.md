# Design: Keel IoT and networking library

* Status: proposed; the open questions are decided (section 15). Nothing
  here is implemented yet
* Base: `main` at 454e4d9 or later
* Scope: a design for `Keel.Net` and the protocol libraries above it.
  This is a repository design document, not book text.

## 1. Summary

Keel gets networking as a **device handle**, `Keel.Net`, in the same shape
as the existing device bindings: `Open`/`Close`, a `Settings` record,
`_Of` getters, status-returning procedures, static buffers, no heap, no
exceptions, and SPARK-friendly types. TCP and UDP sockets are handles
opened on a `Keel.Net` backend.

The approach is **hybrid**:

- **Wrap** the large, battle-tested parts: lwIP in mainloop
  (`NO_SYS`) mode with static pools, and mbedTLS (optionally with an
  ATECC608-style secure element) for TLS.
- **Write natively in SPARK**, above the socket: an MQTT 3.1.1/5 client,
  CoAP, CBOR and JSON parsers, a minimal HTTP client, OTA image checking
  (signature, version, A/B slots) and provisioning state machines. These
  parse untrusted input and are small enough to prove, which is Keel's
  selling point.
- **Do not wrap the Matter C++ SDK directly.** Matter and Thread come
  through a **network coprocessor**: an ESP32 running Espressif's
  esp-matter or Wi-Fi firmware, linked to the Ada MCU by a small framed
  SPI or UART protocol (section 8).

Three backends sit behind `Keel.Net`:

1. **WIZnet W5500** hardware TCP/IP over the existing `SPI_Handle`.
   Fully native, and the first target.
2. **lwIP** on the Pico 2 W's CYW43 Wi-Fi.
3. **Network coprocessor** (ESP32), over the framed link protocol.

Upper protocols are written against the socket handles only, so they run
unchanged on any backend.

## 2. Goals and non-goals

### Goals

- One socket API that works on the W5500, on lwIP/CYW43 and on a
  coprocessor, with no change to the code above it.
- No heap and no RTOS requirement: fixed-size pools, caller-owned
  buffers, a polled step model. Jorvik tasks are optional.
- Every parser of untrusted network input (MQTT, CoAP, CBOR, JSON, HTTP
  responses, OTA manifests, the coprocessor link framing) is SPARK and
  proved free of run-time errors, with bounds and well-formedness
  contracts.
- TLS available where the backend can carry it, with private keys kept
  in a secure element where one is fitted.
- Safe firmware update checking: signature, version and rollback
  protection, A/B slots.
- Testable on the host: a fake network backend in `keel_host`, interop
  against real brokers and servers, and fuzzing of the parsers.

### Non-goals

- Importing or binding the Matter C++ SDK (`connectedhomeip`) into Ada.
- A native IPv6/UDP stack for Thread in the first three phases (a
  possible later port, section 14).
- A web server, TLS server, or a full HTTP client (only a minimal
  client: GET/POST of bounded bodies, for OTA download and simple APIs).
- Sockets API compatibility with BSD sockets or blocking calls.
- Dynamic allocation, exceptions, or a requirement for Ada tasking.
- Certification work (for example Matter certification); the
  coprocessor firmware carries that burden.

## 3. Layers

```mermaid
flowchart TB
  subgraph App["Application"]
    A1["Weather node, shop terminal, ..."]
  end
  subgraph Native["Native SPARK protocol libraries (untrusted input)"]
    M["Keel.Net.MQTT<br/>3.1.1 / 5 client"]
    C["Keel.Net.CoAP<br/>client"]
    H["Keel.Net.HTTP<br/>minimal client"]
    CB["Keel.CBOR"]
    JS["Keel.JSON"]
    OTA["Keel.OTA<br/>image + manifest check, A/B slots"]
    PR["Keel.Net.Provisioning<br/>state machines"]
  end
  subgraph Sock["Keel.Net sockets"]
    TCP["TCP_Socket"]
    UDP["UDP_Socket"]
    TLS["Keel.Net.TLS<br/>(stream wrapper)"]
  end
  subgraph Net["Keel.Net (network handle)"]
    N["Net_Handle: Open/Close, Poll,<br/>Settings, _Of getters"]
  end
  subgraph Back["Backends (Keel.Net.Backend interface)"]
    B1["Keel.Net.W5500<br/>native, SPI"]
    B2["Keel.Net.LWIP<br/>lwIP NO_SYS + CYW43"]
    B3["Keel.Net.Coprocessor<br/>framed SPI/UART link"]
    B4["Keel.Net.Fake<br/>keel_host"]
  end
  subgraph Ext["Outside the Ada proof"]
    W["W5500 chip:<br/>hardwired TCP/IP"]
    L["lwIP + CYW43 driver (C)"]
    MB["mbedTLS (C) / ATECC608"]
    CP["ESP32: esp-matter /<br/>Wi-Fi firmware"]
  end
  A1 --> M & C & H & OTA & PR
  M & C & H --> CB & JS
  M & H --> TCP
  C --> UDP
  OTA --> H
  TCP & UDP --> TLS
  TLS --> N
  TCP & UDP --> N
  N --> B1 & B2 & B3 & B4
  B1 --> W
  B2 --> L
  B3 --> CP
  TLS -.-> MB
```

TLS is drawn as a wrapper around a connected TCP socket (and, later, a
DTLS wrapper around UDP for CoAP). It is optional per connection.

## 4. Ada API sketches

These are **spec fragments only**: names, shapes and contracts to agree
on, not compilable code. The final specs may split packages differently.

### 4.1 Keel.Net

```ada
package Keel.Net
  with SPARK_Mode
is
   type Net_Status is
     (Ok, In_Use, Not_Open, Not_Supported, Invalid_Config, Io_Error,
      Not_Ready,
      --  appended for networking (see section 7)
      Would_Block, Timeout, Not_Connected, Connection_Refused,
      Connection_Closed, Connection_Reset, Unreachable,
      No_Resources, Name_Not_Resolved, Protocol_Error,
      Security_Error);

   subtype Device_Status is Net_Status range Ok .. Not_Ready;

   type Link_State is (Link_Down, Link_Up, Address_Ready);

   type IPv4_Address is array (1 .. 4) of Byte;
   type Port_Number is range 0 .. 65_535;

   type Address_Mode is (Static, DHCP);

   type Settings is record
      Mode    : Address_Mode := DHCP;
      Address : IPv4_Address := (others => 0);
      Netmask : IPv4_Address := (others => 0);
      Gateway : IPv4_Address := (others => 0);
   end record;

   type Net_Handle is abstract tagged limited private;

   procedure Open
     (N : in out Net_Handle; Config : Settings; Stat : out Net_Status)
   is abstract;

   procedure Close (N : in out Net_Handle; Stat : out Net_Status)
   is abstract;

   --  Drive the backend once: move received data into socket buffers,
   --  send queued data, run timers. Never blocks. Call it from the
   --  main loop, or from a Jorvik periodic task (section 6).
   procedure Poll
     (N : in out Net_Handle; Now : Keel.Time.Time; Stat : out Net_Status)
   is abstract;

   function Is_Open (N : Net_Handle'Class) return Boolean;
   function Settings_Of (N : Net_Handle'Class) return Settings;
   function Link_State_Of (N : Net_Handle'Class) return Link_State;
   function Address_Of (N : Net_Handle'Class) return IPv4_Address;
private
   --  ...
end Keel.Net;
```

Names resolve through a separate resolver interface, because the W5500
does not resolve names itself: the datasheet lists TCP, UDP, IPv4, ICMP,
ARP, IGMP and PPPoE as its hardwired protocols
([W5500 datasheet v1.1.0][w5500]). DNS is therefore a native SPARK client
over a UDP socket, usable on every backend.

### 4.2 Socket handles

```ada
generic
   Max_TCP : Positive;   --  sockets this backend can open
   Max_UDP : Positive;
package Keel.Net.Sockets
  with SPARK_Mode
is
   type TCP_Socket is limited private;
   type UDP_Socket is limited private;
   type Socket_State is
     (Closed, Opening, Listening, Connecting, Connected,
      Closing, Failed);

   --  Buffers are supplied by the caller and stay owned by the socket
   --  until Close (section 5, decision 3).
   procedure Open_TCP
     (N       : in out Net_Handle'Class;
      S       : out TCP_Socket;
      Rx, Tx  : not null access Byte_Array;
      Stat    : out Net_Status);

   procedure Connect
     (S : in out TCP_Socket; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);
   --  Returns Ok once started; Connecting until Poll reports the
   --  result. A refused or failed connect sets Failed.

   procedure Listen
     (S : in out TCP_Socket; Port : Port_Number; Stat : out Net_Status);

   --  Copies up to Data'Length bytes already received; Last is the
   --  last index written. Would_Block if nothing is available and the
   --  connection is still open; Connection_Closed after the peer
   --  closed and the buffer is drained.
   procedure Receive
     (S : in out TCP_Socket; Data : out Byte_Array; Last : out Natural;
      Stat : out Net_Status);

   --  Queues as much as fits in the socket's TX buffer; Sent is the
   --  number of bytes accepted (may be less than Data'Length).
   procedure Send
     (S : in out TCP_Socket; Data : Byte_Array; Sent : out Natural;
      Stat : out Net_Status);

   procedure Close (S : in out TCP_Socket; Stat : out Net_Status);

   function State_Of (S : TCP_Socket) return Socket_State;
   function Available_Of (S : TCP_Socket) return Natural;
   --  bytes received and not yet read
   function Space_Of (S : TCP_Socket) return Natural;
   --  bytes the TX buffer can still accept

   procedure Open_UDP
     (N : in out Net_Handle'Class; S : out UDP_Socket;
      Local_Port : Port_Number;
      Rx, Tx : not null access Byte_Array;
      Stat : out Net_Status);

   --  One datagram per call. Too large a datagram is Protocol_Error
   --  or truncated, as the backend reports it; the contract says which.
   procedure Send_To
     (S : in out UDP_Socket; Data : Byte_Array;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);
   procedure Receive_From
     (S : in out UDP_Socket; Data : out Byte_Array; Last : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status);
   procedure Close (S : in out UDP_Socket; Stat : out Net_Status);
end Keel.Net.Sockets;
```

A socket refers to its network handle by slot index, not by access
value, so sockets stay free of access types in the SPARK sense and the
pool can be checked for use-after-close.

### 4.3 Backend interface

Each backend derives from `Keel.Net.Net_Handle` and implements a
set of socket primitives that
`Keel.Net.Sockets` dispatches to. Keeping them in a separate abstract
type lets a backend be proved or tested on its own.

```ada
package Keel.Net.Backend
  with SPARK_Mode
is
   type Backend_Handle is abstract new Keel.Net.Net_Handle with private;

   type Socket_Slot is range 0 .. 255;   --  backend-local index
   No_Slot : constant Socket_Slot := 0;

   type Transport is (TCP, UDP);

   procedure Acquire_Slot
     (B : in out Backend_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status) is abstract;
   procedure Release_Slot
     (B : in out Backend_Handle; Slot : Socket_Slot;
      Stat : out Net_Status) is abstract;

   procedure Start_Connect
     (B : in out Backend_Handle; Slot : Socket_Slot;
      To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status) is abstract;
   procedure Start_Listen
     (B : in out Backend_Handle; Slot : Socket_Slot;
      Port : Port_Number; Stat : out Net_Status) is abstract;
   procedure Bind_UDP
     (B : in out Backend_Handle; Slot : Socket_Slot;
      Port : Port_Number; Stat : out Net_Status) is abstract;

   --  Move bytes between the backend and the socket's buffers. The
   --  backend calls into the socket buffers only from Poll.
   procedure Slot_State
     (B : Backend_Handle; Slot : Socket_Slot;
      State : out Socket_State) is abstract;

   procedure Start_Close
     (B : in out Backend_Handle; Slot : Socket_Slot;
      Stat : out Net_Status) is abstract;
private
   --  ...
end Keel.Net.Backend;
```

Because tagged types and generic instantiations of tagged derivations
must be at library level on the light runtime, each backend is a
library-level package (`Keel.Net.W5500`, `Keel.Net.LWIP`,
`Keel.Net.Coprocessor`) and every instantiation of
`Keel.Net.Sockets` is declared at library level by the application.

### 4.4 MQTT client handle

```ada
type MQTT_Version is (V_3_1_1, V_5);
--  Phase 1 supports QoS 0 and 1 only (decision 9). Exactly_Once (QoS 2)
--  is added later, together with saved sessions.
type QoS is (At_Most_Once, At_Least_Once);

type Client_State is
  (Disconnected, Connecting, Connected, Disconnecting, Failed);

type Client
  (Version     : MQTT_Version;
   Rx_Size     : Positive;     --  largest packet accepted
   Tx_Size     : Positive;
   Max_Pending : Positive)     --  unacknowledged QoS 1 publishes
is limited private;

type Connect_Settings is record
   Client_Id     : Bounded_String;
   Keep_Alive_S  : Natural := 60;
   Clean_Start   : Boolean := True;  --  phase 1 connects with a clean
                                     --  session; saved sessions later
   --  credentials are references to storage, never copied into logs
   ...
end record;

--  Bind the client to an already connected byte stream: a plain TCP
--  socket or a TLS stream, both through Keel.Net.Stream (section 4.5,
--  decision 4). The minimal HTTP client is written against the same
--  interface.
procedure Attach
  (C : in out Client; Stream : in out Stream_Handle'Class;
   Stat : out Net_Status);

procedure Connect
  (C : in out Client; Config : Connect_Settings; Stat : out Net_Status);

procedure Publish
  (C : in out Client; Topic : String; Payload : Byte_Array;
   Level : QoS; Retain : Boolean; Stat : out Net_Status);

procedure Subscribe
  (C : in out Client; Filter : String; Level : QoS;
   Stat : out Net_Status);

--  Parse whatever the stream has delivered, send acknowledgements and
--  keep-alive pings. Incoming messages are reported through Next.
procedure Step
  (C : in out Client; Now : Keel.Time.Time; Stat : out Net_Status);

--  The next received PUBLISH, as bounds into the client's RX buffer;
--  valid until Release. No copy.
procedure Next
  (C : in out Client; Topic_First, Topic_Last : out Natural;
   Payload_First, Payload_Last : out Natural; Found : out Boolean);
procedure Release (C : in out Client);

function State_Of (C : Client) return Client_State;
function Pending_Of (C : Client) return Natural;
```

Protocol rules the MQTT state machine encodes include, from
[MQTT 3.1.1][mqtt311]: the first packet from a client must be CONNECT
([MQTT-3.1.0-1]); a PUBLISH must not have both QoS bits set, and a
receiver of one must close the connection ([MQTT-3.3.1-4]); QoS > 0
packets carry a non-zero 16-bit packet identifier ([MQTT-2.3.1-1]); and
on reconnect with a stored session, unacknowledged PUBLISH (QoS > 0) and
PUBREL packets are resent with their original identifiers
([MQTT-4.4.0-1]); the resend on reconnect applies once saved sessions
are supported, after phase 1. [MQTT 5.0][mqtt5] adds properties such as Maximum
Packet Size and Topic Alias, which the client must bound the same way.

### 4.5 Stream interface

Plain TCP and TLS present the same non-blocking byte-stream interface,
so MQTT and the minimal HTTP client work unchanged over either
(decision 4). A `TCP_Socket` is adapted to it; `Keel.Net.TLS` wraps a
stream and is itself a stream.

```ada
package Keel.Net.Stream
  with SPARK_Mode
is
   type Stream_Handle is abstract tagged limited private;

   --  Non-blocking, like the socket calls: Would_Block if no data is
   --  available yet, Connection_Closed after an orderly close.
   procedure Read
     (S : in out Stream_Handle; Data : out Byte_Array;
      Last : out Natural; Stat : out Net_Status) is abstract;

   procedure Write
     (S : in out Stream_Handle; Data : Byte_Array;
      Sent : out Natural; Stat : out Net_Status) is abstract;

   function Is_Open (S : Stream_Handle'Class) return Boolean;
   function Available_Of (S : Stream_Handle'Class) return Natural;
   function Space_Of (S : Stream_Handle'Class) return Natural;
end Keel.Net.Stream;
```

A protocol client refers to its stream through a slot or index held by
the application rather than storing an access value, in the same way as
sockets refer to their network handle (section 4.2).

## 5. Memory model

### 5.1 Principles

- **No heap in Ada code.** Every buffer is either a discriminant-sized
  component of a handle or a caller-owned array passed at `Open`.
- **Static pools in C code.** lwIP is configured to allocate from its
  memory pools rather than the C library heap: `opt.h` documents
  `MEM_USE_POOLS` ("Use an alternative to malloc() by allocating from a
  set of memory pools of various sizes") and notes that
  `MEMP_MEM_MALLOC` makes pools come from the heap instead
  ([lwIP opt.h][lwipopt]). mbedTLS has a buffer allocator,
  `MBEDTLS_MEMORY_BUFFER_ALLOC_C`, that serves allocations from a
  fixed buffer instead of `calloc`/`free`
  ([mbedTLS 3.6 config][mbedtls36cfg]). Pool sizes are chosen per
  application and measured; this document deliberately gives no
  numbers.
- **The W5500 keeps its own buffers.** It has 32 KB of internal memory
  for TX/RX buffers, 16 KB for TX and 16 KB for RX, with 8 hardware
  sockets, each initially allocated 2 KB in each direction
  ([W5500 datasheet][w5500], sections 3.2-3.3). The Ada side only needs
  staging space for SPI transfers.

### 5.2 Buffer ownership

| Buffer | Owner | Borrowed by | Lifetime rule |
|---|---|---|---|
| Socket RX/TX arrays | Application (passed to `Open_TCP`/`Open_UDP`) | Socket; backend writes RX and reads TX only inside `Poll` | Valid from `Open_*` until `Close`; not reused while the socket is open |
| MQTT/CoAP/HTTP parse buffers | The protocol client (discriminant-sized) | Application, through `Next` views (bounds only) | View valid until `Release` or the next `Step` |
| CBOR/JSON input | Caller | Parser reads only | Parser never writes the input; outputs are bounds or caller buffers |
| Link-protocol frame buffer (coprocessor) | Coprocessor backend | Decoder | One frame at a time, bounded by `Max_Frame` |
| OTA image chunks | Application / flash driver | `Keel.OTA` verifier | Verifier reads flash back; it keeps only hash state |
| lwIP pbufs, mbedTLS buffers | C pools | C code only | Never handed to Ada as pointers; copied into socket buffers |

Data crosses the C/Ada boundary by copy into Ada-owned buffers. That
costs a copy but keeps every Ada pointer out of C and every C lifetime
out of SPARK.

## 6. Concurrency without an RTOS

### 6.1 Polled step model

Everything is driven by explicit steps:

1. `Keel.Net.Poll (N, Now, Stat)` lets the backend make progress.
   - W5500: read each open socket's status (`Sn_SR`) and received size
     (`Sn_RX_RSR`), copy received bytes into the socket RX buffer, and
     copy queued TX bytes into the socket TX buffer
     ([W5500 datasheet][w5500], socket registers).
   - lwIP: feed queued received frames to `netif->input` and call
     `sys_check_timeouts()` periodically, as the lwIP mainloop
     (`NO_SYS`) documentation describes; in this mode only the raw,
     callback-style API is available ([lwIP NO_SYS][lwipnosys],
     [lwIP raw API][lwipraw]). lwIP callbacks copy into the socket
     buffers and return; they never call Ada application code.
   - Coprocessor: exchange link frames (section 8).
2. Each protocol client runs its `Step`, which reads from and writes
   to its socket without blocking, returning `Would_Block`-style
   statuses instead.
3. The application handles events reported by the clients.

Interrupt handlers only move bytes (for example, UART or SPI receive
into a ring) and set flags; they never parse. `Keel.Ring_Buffers` is
already a proved single-producer, single-consumer ring for this
([Parsing and buffers](../../guide/libraries/parsing.md)).

### 6.2 Optional Jorvik tasks

On the tasking runtime (`keel_seam_jorvik`, see [The seams](../../guide/concepts/seams.md)),
a single network task can own the `Net_Handle` and all protocol
clients and run steps 1-3 periodically with
`Keel.Exec.Jorvik.Periodic`. Application tasks exchange data with it
through queues or double buffers, so the networking code itself stays
single-threaded and needs no locks. No backend is called from more than
one task.

## 7. Error and status model

Keel's HAL uses status results and no exceptions
([Errors, contracts and SPARK](../../guide/concepts/errors.md)).
`Keel.Device.Status` is `(Ok, In_Use, Not_Open, Not_Supported,
Invalid_Config, Io_Error, Not_Ready)`.

Decided: `Keel.Net.Net_Status` **starts with the same literals in the
same order** and appends networking values (section 4.1). Existing
device statuses convert by name, and a device status returned by a bus
(for example an SPI error from the W5500 backend) maps directly. The
existing `Keel.Device.Status` type is not changed, so no device binding
is affected. Adding literals to a shared type would break exhaustive
`case` statements in existing code; a separate type avoids that.

| Value | Meaning |
|---|---|
| `Ok` .. `Not_Ready` | As in `Keel.Device.Status` |
| `Would_Block` | Nothing to read or no space to write yet; try after `Poll` |
| `Timeout` | An operation or keep-alive deadline passed |
| `Not_Connected` | The socket is not connected |
| `Connection_Refused` | The peer refused the connection |
| `Connection_Closed` | The peer closed cleanly and buffered data is drained |
| `Connection_Reset` | The connection was reset or aborted |
| `Unreachable` | No route, or the link is down |
| `No_Resources` | No free socket slot or pool element |
| `Name_Not_Resolved` | DNS lookup failed |
| `Protocol_Error` | Malformed or out-of-order input from the peer |
| `Security_Error` | TLS handshake, certificate or signature failure |

Protocol libraries may use their own finer result types (for example
`Keel.CBOR.Decode_Status`) for parse errors, and map them to
`Protocol_Error` at the connection level. MQTT and CoAP error codes
from the peer are reported as values, not as statuses.

## 8. Coprocessor link protocol

### 8.1 Why

esp-matter is Espressif's Matter SDK for the ESP32 series, "built on top
of the open source Matter SDK" (`connectedhomeip`)
([esp-matter repository][espmatterrepo]). Espressif lists Wi-Fi SoCs for
Matter-over-Wi-Fi and 802.15.4 SoCs such as the ESP32-C6 and the
ESP32-H series for Matter-over-Thread ([esp-matter introduction][espmatterintro]).
Matter itself is an IP-based application-layer standard compatible with
Thread and Wi-Fi ([connectedhomeip README][chip]). Putting esp-matter on
a separate ESP32 keeps C++ Matter, Thread and Wi-Fi code off the Ada
MCU; the Ada MCU only speaks a small framed protocol, which can be
proved. The ESP32-P4 also appears among
esp-matter's documentation targets and can serve as a development target
for the link.

Espressif's ESP-Hosted already uses an ESP SoC as a wireless
co-processor over SDIO, SPI or UART ([ESP-Hosted][esphosted]), but it
exposes Wi-Fi, Bluetooth and 802.15.4 below the host's own stacks. The
design here puts **Matter and the IP stack** on the coprocessor and
exposes a higher-level command set, so the Ada side never sees Thread,
IPv6 or Matter session security.

### 8.2 Transports

- **SPI** (first, decision 6): the coprocessor is the peripheral. The MCU clocks transfers;
  a coprocessor-driven "data ready" GPIO tells the MCU when to clock.
  Chip select bounds each transaction.
- **UART** (later): asynchronous, full duplex. Frames are COBS-encoded
  and delimited by a zero byte (decision 5).

Both carry the same frame format (section 8.3).

### 8.3 Frame format

All multi-byte integers are little-endian.

| Offset | Size | Field | Notes |
|---|---|---|---|
| 0 | 1 | `SOF` | Fixed start byte, a framing check on SPI |
| 1 | 1 | `Version` | Protocol version; mismatch is rejected |
| 2 | 1 | `Type` | Request, Response, Event, Ack, Nak |
| 3 | 1 | `Flags` | Reserved bits must be zero |
| 4 | 2 | `Seq` | Sequence number, echoed in Response/Ack/Nak |
| 6 | 2 | `Command` | Command or event identifier |
| 8 | 2 | `Length` | Payload length, at most `Max_Frame - Header - CRC` |
| 10 | `Length` | `Payload` | Command-specific, fixed binary fields defined per command (decision 5) |
| 10+`Length` | 2 | `CRC` | CRC over bytes 1 .. 9+`Length` |

`Max_Frame` is a compile-time constant agreed by both sides in the
hello exchange, bounded by the Ada buffer size. Payloads use fixed
binary fields rather than CBOR, so each command's layout is known at
compile time and the decoder's bounds checks are straightforward
(decision 5).

On UART, the whole frame above is encoded with Consistent Overhead Byte
Stuffing (COBS), which removes every zero byte from the encoded data, and
followed by a zero byte as the delimiter ([COBS paper][cobs]). The
receiver splits the byte stream at zero bytes, decodes, then checks the
frame. A decoding error or failed check drops that frame only, and the
next zero byte resynchronises the stream. On SPI, chip select bounds
each transaction, so frames are sent unencoded. The COBS encoder and
decoder are SPARK and join the proof targets of section 8.6.

### 8.4 Commands

| Group | Commands | Events |
|---|---|---|
| Link | `Hello` (versions, `Max_Frame`, capabilities), `Ping`, `Reset` | `Booted`, `Fault` |
| Network | `Net_Status`, `Provision_WiFi` (later) | `Net_Up`, `Net_Down` |
| Sockets (coprocessor as TCP/IP backend) | `Sock_Open`, `Sock_Connect`, `Sock_Listen`, `Sock_Send`, `Sock_Close`, `UDP_Send_To` | `Sock_Connected`, `Sock_Data`, `Sock_Closed` |
| Matter | `Matter_Start`, `Matter_Set_Attribute`, `Matter_Get_Attribute`, `Matter_Open_Commissioning`, `Matter_Factory_Reset` | `Matter_Attribute_Written`, `Matter_Commissioned`, `Matter_Command` |

Socket commands make the coprocessor one more `Keel.Net` backend, so
MQTT and the other upper protocols run on it unchanged. Matter commands
carry attribute values in the application's own terms; the coprocessor
maps them onto the Matter data model.

### 8.5 Reliability

- Each Request gets a Response, Ack or Nak with the same `Seq`.
- Unacknowledged requests are retried after a timeout, up to a bounded
  number of times; duplicates are detected by `Seq` on the receiver.
- Events are acknowledged by the MCU; the coprocessor retries them.
- A frame with a bad CRC, bad length, unknown version or non-zero
  reserved flags is dropped and counted; the decoder resynchronises at
  the next `SOF`.

### 8.6 Provable Ada side

- **Decoder**: a SPARK state machine over a fixed buffer. Proved: no
  index out of bounds, `Length` never exceeds the buffer, the decoder
  always makes progress or returns to hunting for `SOF`, and accepted
  frames satisfy the header constraints.
- **Encoder**: proved to write only within the output buffer and to
  produce a frame the decoder accepts (round trip).
- **COBS codec** (UART): proved free of run-time errors, with output
  bounded by the encoded-size limit and a decode/encode round trip.
- **Link state machine**: proved that retries are bounded, sequence
  matching is correct, and the state is always one of the defined
  states.
- The coprocessor firmware is outside the proof; the Ada side treats
  everything it receives as untrusted.

## 9. Security

### 9.1 TLS

- **mbedTLS 3.6 LTS** is the chosen version (decision 8). mbedTLS
  implements TLS and DTLS and is aimed at embedded systems
  ([mbedTLS README][mbedtls]). TLS 1.3 and DTLS are configuration
  options (`MBEDTLS_SSL_PROTO_TLS1_3`, `MBEDTLS_SSL_PROTO_DTLS`,
  [mbedTLS config][mbedtlscfg]). [RFC 7925][rfc7925] profiles TLS and
  DTLS 1.2 for constrained IoT devices and is the starting point for
  the cipher-suite and certificate choices.
- **Memory**: mbedTLS uses its buffer allocator (section 5.1).
- **Placement**: TLS runs on the Ada MCU for the W5500 and lwIP
  backends, wrapping a TCP socket. For the coprocessor backend, TLS
  also ends on the Ada MCU, over a coprocessor socket, so the
  coprocessor only carries ciphertext and never sees plaintext
  (decision 7). Matter's own session security stays on the coprocessor.
- **Not proved**: mbedTLS is C. The Ada TLS wrapper is SPARK and checks
  buffer bounds and state transitions at the boundary, but the TLS
  implementation itself is trusted, like lwIP.
- DTLS for CoAP is a later addition; [RFC 7252][rfc7252] defines CoAP's
  security modes.

### 9.2 Secure element

An ATECC608B offers hardware-based key storage, ECDSA sign/verify,
ECDH, SHA-256, and TLS 1.2/1.3 key-management support, over I2C or a
single-wire interface ([ATECC608B summary datasheet][atecc]). With one
fitted, the device private key stays in the element and signing or key
agreement for the TLS handshake is delegated to it. It plugs in through
a PSA crypto driver, so mbedTLS uses the element's keys through the PSA
Crypto API (decision 8).

### 9.3 OTA image checking

`Keel.OTA` verifies, before an image is marked bootable:

- the **signature** over the image (or its digest), with the public key
  held on the device;
- the **version**, rejecting downgrades unless explicitly allowed;
- the **integrity** of what was written, by reading it back from flash
  through `Keel.Flash`.

[RFC 9019][rfc9019] describes a firmware update architecture for IoT
and motivates a manifest format; the manifest parser is native SPARK
over CBOR. Two slots (A/B) hold the running and the candidate image; a
candidate that fails to confirm itself is rolled back by the
bootloader. The bootloader itself and slot switching are Volume 3
chapter material and are not specified here.

### 9.4 Proved parsing of untrusted input

Every byte from the network is untrusted. The parsers:

- take the input as a `Byte_Array` and never index outside it;
- reject lengths that exceed the input or the configured maxima
  (for example an MQTT Remaining Length, a CoAP option length
  ([RFC 7252 section 3][rfc7252]), or a CBOR length);
- bound nesting depth for CBOR and JSON;
- decide explicitly whether indefinite-length CBOR items
  ([RFC 8949 section 3.2][rfc8949]) are accepted;
- return a status and never raise.

## 10. SPARK proof targets

| Package | Proof targets |
|---|---|
| `Keel.Net`, `Keel.Net.Sockets` | Absence of run-time errors (AoRTE); slot indices always in range; a closed socket's slot is released once; buffer bounds respected by `Receive`/`Send` |
| `Keel.Net.W5500` | AoRTE; SPI frame construction within buffers; socket buffer size registers consistent with the configured split; pointer arithmetic in the W5500 ring buffers wraps correctly |
| `Keel.Net.LWIP` (Ada side) | AoRTE at the C boundary; copies bounded by socket buffer sizes |
| `Keel.Net.Coprocessor` | Section 8.6 |
| `Keel.CBOR` | AoRTE; returned bounds inside the input; decoder advances on every item; depth bounded |
| `Keel.JSON` | AoRTE; string and escape handling within bounds; depth bounded |
| `Keel.Net.MQTT.Codec` | AoRTE; Remaining Length decoding bounded and canonical; packet fields inside the packet; round trip encode/decode |
| `Keel.Net.MQTT` (client) | AoRTE; state machine only in defined states; pending QoS table bounded; protocol-rule checks (section 4.4) |
| `Keel.Net.CoAP` | AoRTE; header, token and option parsing within the datagram; retransmission counters bounded |
| `Keel.Net.HTTP` | AoRTE; status line and header parsing bounded; body length bounded |
| `Keel.Net.DNS` | AoRTE; name compression pointers never loop (bounded jumps) and stay within the message |
| `Keel.OTA` | AoRTE; version comparison correct; slot state transitions valid; an image is bootable only after signature and version checks pass |
| `Keel.Net.Provisioning` | AoRTE; state machine transitions valid; credentials never written to logs (by construction) |

Proof results go on the proof page (`guide/concepts/proof.md`) through
`tools/proof-report`, as for the other crates.

## 11. Testing

- **Host fake backend**: `Keel.Net.Fake` in `keel_host`, next to the
  existing bus fakes (`Keel.Bus.SPI.Fake` and others). It is a
  `Net_Handle` whose "network" is a script: canned peer bytes, delays,
  disconnects, resets and partial reads. Protocol clients are tested
  against it in `tests/net_host`. A fake W5500 (SPI-level register
  model) tests the W5500 backend on the host.
- **Interop**: on the host (native builds of the protocol libraries over
  host sockets, or the fake link fed by a bridge), and on hardware:
  - MQTT client against [Eclipse Mosquitto](https://mosquitto.org/):
    connect, QoS 0/1/2 publish and subscribe, retained messages,
    keep-alive, reconnect with session restore, MQTT 5 properties.
  - CoAP client against a CoAP server (for example libcoap's
    `coap-server`): GET/PUT, confirmable and non-confirmable messages,
    retransmission on loss.
  - TLS against a test server with known certificates, including
    rejection of expired and wrong-host certificates.
- **Fuzzing**: the CBOR, JSON, MQTT, CoAP, HTTP, DNS, OTA manifest and
  link-frame decoders, with coverage-guided fuzzing on the host and a
  corpus of valid messages; every crash or sanitizer finding becomes a
  regression test.
- **Hardware-in-the-loop**: W5500 on the Pico 2, Pico 2 W Wi-Fi, and an
  ESP32-C6 as coprocessor, following the existing `tests/hil` pattern.

## 12. Wrap vs native vs coprocessor

| Component | Choice | Alternatives considered | Rationale |
|---|---|---|---|
| Ethernet TCP/IP | **Native driver for W5500** | lwIP over an Ethernet MAC | The W5500 implements TCP, UDP and IPv4 in hardware with 8 sockets ([datasheet][w5500]); the Ada driver is small and provable, with no C stack |
| Wi-Fi TCP/IP (Pico 2 W) | **Wrap lwIP** | Native IP stack | lwIP is mature, supports mainloop mode without an OS and pool allocation ([NO_SYS][lwipnosys], [opt.h][lwipopt]); a native stack is large to prove and not Keel's differentiator |
| TCP/UDP socket API | **Native** `Keel.Net` | BSD-style API | Matches the device-handle conventions; non-blocking and SPARK-friendly |
| DNS | **Native** SPARK client | lwIP DNS; W5500 has none | Works on all backends; parses untrusted replies, so worth proving |
| TLS / DTLS | **Wrap mbedTLS**; optional **secure element** | Native TLS | TLS is large and security-critical in ways proof of memory safety alone does not cover; a reviewed library is the safer choice |
| MQTT client | **Native** SPARK | lwIP MQTT app; other C clients | Parses untrusted input, small, protocol rules expressible as contracts |
| CoAP | **Native** SPARK | libcoap | Small; UDP-based; untrusted input |
| CBOR / JSON | **Native** SPARK | C libraries | Small parsers, untrusted input, reusable for OTA manifests and the link protocol |
| HTTP client (minimal) | **Native** SPARK | lwIP http client | Small; used for OTA downloads |
| OTA checking | **Native** SPARK (signature verification via mbedTLS or secure element) | Vendor bootloaders | Policy (version, slots, confirmation) is small and worth proving; crypto primitive is wrapped |
| Provisioning | **Native** SPARK state machines | — | Small state machines with clear invariants |
| Matter / Thread | **Coprocessor** (esp-matter on ESP32) | Wrap connectedhomeip; native | connectedhomeip is a large C++ SDK; a coprocessor avoids importing it while giving Matter and Thread; a native TLV codec may come later |
| Thread IPv6/UDP | **Coprocessor** now; maybe native much later | Native | Large; only needed if Thread must run on the Ada MCU |

## 13. Risks

| Risk | Mitigation |
|---|---|
| lwIP and CYW43 driver integration on the Pico 2 W is C-heavy and board-specific | Isolate behind `Keel.Net.LWIP`; phase 2 starts only after phase 1 proves the socket API |
| W5500 needs one chip-select assertion per SPI frame; `SPI_Handle` on `main` drives chip select per transfer | Build each frame (address, control byte, data) in one buffer and use one `Transfer`; the hold/stream primitives proposed in draft PR #9 would allow streaming without the copy, but this design does not depend on them |
| W5500 is IPv4 only | Accept for phase 1; IPv6 comes with lwIP (phase 2) or the coprocessor |
| Additive statuses vs a separate status type | Separate `Net_Status` with the same leading literals (section 7) |
| Coprocessor protocol grows toward a second RPC framework | Keep the command set small and versioned; payloads bounded |
| mbedTLS version churn (3.6 LTS vs 4.x, crypto moved to TF-PSA-Crypto) | mbedTLS 3.6 LTS is chosen (decision 8); keep the Ada TLS wrapper thin so a later move to 4.x stays local |
| Proof effort for protocol state machines larger than expected | Prove codecs first; state machines with bounded tables |
| Matter specification access and certification | The coprocessor firmware uses Espressif's SDK; Keel only specifies its own link protocol |

## 14. Phase plan

| Phase | Contents | Exit criteria | Volume 3 mapping |
|---|---|---|---|
| 1 | `Keel.Net`, sockets, backend interface, host fake, W5500 backend, DNS, MQTT 3.1.1 client, CBOR | Socket API agreed; W5500 backend passes host tests with the fake W5500 and hardware tests on a Pico 2 with W5500; MQTT client interoperates with Mosquitto at QoS 0 and 1; CBOR and MQTT codec proved (0 unproved checks) and fuzzed without findings; proof page updated | Vol 3 "TCP/IP, MQTT and TLS" (wired part) |
| 2 | lwIP backend on Pico 2 W CYW43, mbedTLS 3.6 LTS TLS wrapper, secure element option, MQTT 5, HTTP client | Pico 2 W joins Wi-Fi and gets an address; MQTT over TLS interoperates with Mosquitto; certificate failures rejected; lwIP and mbedTLS run without the C heap; Ada boundary code proved | Vol 3 "Wi-Fi Bring-Up" and "TCP/IP, MQTT and TLS" |
| 3 | Coprocessor link protocol over SPI, Ada side proved, ESP32 coprocessor firmware command set (firmware in a separate repository, decision 10), Matter commands, CoAP, OTA checking, provisioning | Link decoder, encoder and state machine proved; link survives injected CRC errors and resets; a Matter attribute set from the Ada MCU is visible to a Matter controller through the coprocessor; OTA rejects bad signatures and downgrades; A/B rollback demonstrated | Vol 3 "Bootloaders and Over-the-Air Updates"; capstone "Keel Weather Node" |
| 4 | Selective native ports: Matter TLV codec and data model in SPARK; much later, maybe a minimal native IPv6/UDP stack for Thread | Each port justified by a use case; proved; interop-tested | Later volumes |

## 15. Decisions

The open questions of the first draft were decided by Vincent on
17 December 2026.

| # | Question | Decision | Reason |
|---|---|---|---|
| 1 | Where design docs live | Design docs live in `docs/design/` | Keeps them beside `docs/adr/`, outside the `guide/` docs site |
| 2 | Status type | A separate `Keel.Net.Net_Status` that starts with the `Keel.Device.Status` values in the same order; `Keel.Device.Status` stays unchanged | Device bindings are unaffected, and existing exhaustive `case` statements on `Keel.Device.Status` keep compiling (section 7) |
| 3 | Socket buffers | Caller-owned socket buffers, passed at open | The application decides sizes and placement; sockets carry no large discriminant-sized arrays (sections 4.2 and 5) |
| 4 | Stream abstraction | Plain TCP and TLS share one stream interface, which MQTT and HTTP are written against | One protocol implementation serves plain and TLS connections (section 4.5) |
| 5 | Link payload encoding and UART framing | Fixed binary fields for coprocessor link payloads, not CBOR; UART frames use COBS | Fixed layouts are known at compile time and simple to bound in SPARK; COBS delimits UART frames unambiguously with a zero byte (section 8.3) |
| 6 | Link transport order | SPI first for the coprocessor link | Chip select bounds each transaction, and it uses the existing `SPI_Handle` |
| 7 | TLS on the coprocessor backend | TLS ends on the Ada MCU, so the coprocessor never sees plaintext | Plaintext and keys stay on the proved Ada side; the coprocessor carries only ciphertext (section 9.1) |
| 8 | mbedTLS version and secure element | mbedTLS 3.6 LTS; the secure element plugs in through PSA crypto drivers | 3.6 is a long-term-support branch; PSA drivers give a defined way to keep private keys in the element (section 9.2) |
| 9 | MQTT scope for phase 1 | Phase 1 MQTT supports QoS 0 and 1 only; QoS 2 and saved sessions come later | Keeps the first proved client smaller; QoS 2 and session storage add state (section 4.4) |
| 10 | Coprocessor firmware | Keel specifies the coprocessor protocol now; the ESP32 firmware will live in a separate repo later | Keeps the C/C++ firmware and its SDK out of the Ada repository |

## References

- [w5500] WIZnet, *W5500 Datasheet*, version 1.1.0.
  <https://docs.wiznet.io/img/products/w5500/W5500_ds_v110e.pdf>
- [lwipnosys] lwIP 2.1.0 documentation, "Mainloop mode (NO_SYS)".
  <https://www.nongnu.org/lwip/2_1_x/group__lwip__nosys.html>
- [lwipraw] lwIP 2.1.0 documentation, "Callback-style APIs" (raw API).
  <https://www.nongnu.org/lwip/2_1_x/group__callbackstyle__api.html>
- [lwipopt] lwIP, `src/include/lwip/opt.h`, heap and memory pool options.
  <https://git.savannah.nongnu.org/cgit/lwip.git/plain/src/include/lwip/opt.h>
- [mqtt311] OASIS, *MQTT Version 3.1.1*, OASIS Standard (also
  ISO/IEC 20922:2016).
  <https://docs.oasis-open.org/mqtt/mqtt/v3.1.1/os/mqtt-v3.1.1-os.html>
- [mqtt5] OASIS, *MQTT Version 5.0*, OASIS Standard.
  <https://docs.oasis-open.org/mqtt/mqtt/v5.0/os/mqtt-v5.0-os.html>
- [rfc7252] RFC 7252, *The Constrained Application Protocol (CoAP)*.
  <https://www.rfc-editor.org/rfc/rfc7252.html>
- [rfc8949] RFC 8949, *Concise Binary Object Representation (CBOR)*.
  <https://www.rfc-editor.org/rfc/rfc8949.html>
- [rfc7925] RFC 7925, *TLS/DTLS Profiles for the Internet of Things*.
  <https://www.rfc-editor.org/rfc/rfc7925.html>
- [rfc9019] RFC 9019, *A Firmware Update Architecture for Internet of
  Things*. <https://www.rfc-editor.org/rfc/rfc9019.html>
- [mbedtls] Mbed TLS README. <https://github.com/Mbed-TLS/mbedtls>
- [mbedtlscfg] Mbed TLS, `include/mbedtls/mbedtls_config.h`
  (development branch).
  <https://github.com/Mbed-TLS/mbedtls/blob/development/include/mbedtls/mbedtls_config.h>
- [mbedtls36cfg] Mbed TLS 3.6 LTS, `include/mbedtls/mbedtls_config.h`,
  BBMBEDTLS_MEMORY_BUFFER_ALLOC_C`.
  <https://github.com/Mbed-TLS/mbedtls/blob/mbedtls-3.6/include/mbedtls/mbedtls_config.h>
- [atecc] Microchip, *ATECC608B CryptoAuthentication Device Summary
  Data Sheet*.
  <https://ww1.microchip.com/downloads/en/DeviceDoc/ATECC608B-CryptoAuthentication-Device-Summary-Data-Sheet-DS40002239B.pdf>
- [espmatterintro] Espressif, *ESP-Matter: Introduction*.
  <https://docs.espressif.com/projects/esp-matter/en/latest/esp32/introduction.html>
- [espmatterrepo] Espressif, `esp-matter` repository.
  <https://github.com/espressif/esp-matter>
- [chip] *connectedhomeip* (Matter SDK) README. The Matter
  specification itself is available from the CSA on request
  (<https://csa-iot.org/developer-resource/specifications-download-request/>).
  <https://github.com/project-chip/connectedhomeip>
- [esphosted] Espressif, *ESP-Hosted* repository.
  <https://github.com/espressif/esp-hosted>
- [cobs] S. Cheshire and M. Baker, "Consistent Overhead Byte
  Stuffing", IEEE/ACM Transactions on Networking, 1999.
  <https://doi.org/10.1109/90.769765>
- Raspberry Pi, *Pico 2 W* datasheet (CYW43439 connected to the RP2350
  via SPI). <https://datasheets.raspberrypi.com/picow/pico-2-w-datasheet.pdf>

[w5500]: https://docs.wiznet.io/img/products/w5500/W5500_ds_v110e.pdf
[lwipnosys]: https://www.nongnu.org/lwip/2_1_x/group__lwip__nosys.html
[lwipraw]: https://www.nongnu.org/lwip/2_1_x/group__callbackstyle__api.html
[lwipopt]: https://git.savannah.nongnu.org/cgit/lwip.git/plain/src/include/lwip/opt.h
[mqtt311]: https://docs.oasis-open.org/mqtt/mqtt/v3.1.1/os/mqtt-v3.1.1-os.html
[mqtt5]: https://docs.oasis-open.org/mqtt/mqtt/v5.0/os/mqtt-v5.0-os.html
[rfc7252]: https://www.rfc-editor.org/rfc/rfc7252.html
[rfc8949]: https://www.rfc-editor.org/rfc/rfc8949.html
[rfc7925]: https://www.rfc-editor.org/rfc/rfc7925.html
[rfc9019]: https://www.rfc-editor.org/rfc/rfc9019.html
[mbedtls]: https://github.com/Mbed-TLS/mbedtls
[mbedtlscfg]: https://github.com/Mbed-TLS/mbedtls/blob/development/include/mbedtls/mbedtls_config.h
[mbedtls36cfg]: https://github.com/Mbed-TLS/mbedtls/blob/mbedtls-3.6/include/mbedtls/mbedtls_config.h
[atecc]: https://ww1.microchip.com/downloads/en/DeviceDoc/ATECC608B-CryptoAuthentication-Device-Summary-Data-Sheet-DS40002239B.pdf
[espmatterintro]: https://docs.espressif.com/projects/esp-matter/en/latest/esp32/introduction.html
[espmatterrepo]: https://github.com/espressif/esp-matter
[chip]: https://github.com/project-chip/connectedhomeip
[esphosted]: https://github.com/espressif/esp-hosted
[cobs]: https://doi.org/10.1109/90.769765
