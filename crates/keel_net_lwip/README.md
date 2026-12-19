# keel_net_lwip: lwIP as a Keel.Net backend (experimental)

**Experimental.** It is not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and may change or be removed.

Part of phase 2 of
[docs/design/iot-networking.md](../../docs/design/iot-networking.md).
`Keel.Net.LWIP.LWIP_Handle` is a `Keel.Net.Backend` handle on lwIP
2.2.1 (BSD-3-Clause, vendored in `vendor/lwip/`, tag
`STABLE-2_2_1_RELEASE`) in `NO_SYS` mode with the raw API and static
pools, so `Keel.Net.Sockets`, `Keel.Net.TCP_Streams`,
`Keel.Net.Resolvers`, `Keel.Net.MQTT` and `Keel.Net.TLS` run on it
unchanged.

## MCU portability

The crate has no RP2350, CYW43 or Pico code. It talks to the network
only through `Keel.Net.Link` (in `keel_net`), so a link driver for the
Pico 2 W CYW43, an ESP32-P4 EMAC or ESP32-S3 Wi-Fi depends on
`keel_net` only. The C code is C99, compiled with `-fno-builtin`, and
carries its own `memcpy`, `memmove`, `memset`, `memcmp`, `strlen`,
`strncmp` and `atoi`, so it needs no C library, heap or OS. lwIP is
configured with `NO_SYS=1`, `MEM_LIBC_MALLOC=0`, `MEMP_MEM_MALLOC=0`.

| Package | What it is | SPARK |
|---|---|---|
| `Keel.Net.LWIP` | `LWIP_Handle (Link)`: `Open` (static IPv4 or DHCP), `Close`, `Poll` (link state, received frames, lwIP timers, sockets), the backend's slot operations, `Seed`, `Assert_Count` | no (C FFI) |
| `Keel.Net.LWIP_State` | Configuration checks, frame bounds, slot numbering, millisecond conversion, mapping of shim codes | yes, proved |
| `Keel.Net.Link` (in `keel_net`) | `Link_Handle`: `Send_Frame`, `Receive_Frame`, `Hardware_Address_Of`, `Is_Up` | yes (spec) |

```ada
Net : Keel.Net.LWIP.LWIP_Handle (My_Link'Access);
...
Net.Open ((Mode => Static, Address => [192, 168, 1, 50],
           Netmask => [255, 255, 255, 0], others => <>), Stat);
loop
   Net.Poll (Keel.Time.Clock, Stat);
   --  sockets, MQTT, TLS ...
end loop;
```

## How it works

- **Poll** asks the link whether it is up, takes up to 16 received
  frames from it into lwIP, runs `sys_check_timeouts()` with `Now` in
  milliseconds, then `Service` moves bytes between lwIP and the
  caller-owned socket buffers.
- **TCP receive**: received pbufs stay chained on the slot until
  `Pull` copies them out and calls `tcp_recved`, so lwIP's receive
  window gives backpressure.
- **UDP receive**: up to 8 datagrams (4096 bytes) are queued per slot;
  more are dropped, as UDP allows.
- **Listening**: one connection per listening slot, as on the W5500.
- **One stack per program**: lwIP keeps its state in globals, so a
  second open `LWIP_Handle` gets `In_Use`.
- **Randomness**: `LWIP_RAND` is a xorshift32 generator; call `Seed`
  with the board's random source before `Open`.

Static pool footprint (lwIP plus shim, `-Os`): about 39 KB of `.bss`
on Cortex-M33 and 42 KB on RISC-V 64, about 33 KB and 50 KB of code.

Host tests: `tests/lwip_host`, including a DHCP lease from a one-address
server on the virtual wire.
