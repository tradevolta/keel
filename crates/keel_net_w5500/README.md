# keel_net_w5500: the WIZnet W5500 as a Keel.Net backend (experimental)

**Experimental.** It is not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and may change or be removed.

Part of phase 1 of
[docs/design/iot-networking.md](../../docs/design/iot-networking.md).
The W5500 is a hardwired TCP/IP chip with eight sockets and 32 KB of
buffer memory, on SPI mode 0 or 3. `Keel.Net.W5500.W5500_Handle` is a
`Keel.Net.Backend` handle on any `Keel.Device` SPI handle, so
`Keel.Net.Sockets`, `Keel.Net.TCP_Streams`, `Keel.Net.Resolvers` and
`Keel.Net.MQTT` run on it unchanged.

| Package | What it is | SPARK |
|---|---|---|
| `Keel.Net.W5500` | `W5500_Handle (Bus)`: `Set_Hardware_Address`, `Set_Buffer_Split`, `Open` (reset, `VERSIONR` check, addresses, split), `Close`, `Poll` (link, then every socket's bytes), and the backend's slot operations | no (holds an access to the SPI handle) |
| `Keel.Net.W5500_Frames` | The frame header and control byte, the buffer split (sizes 0, 1, 2, 4, 8 or 16 KB, each direction at most 16 KB), 16-bit ring pointer arithmetic, the UDP receive header | yes, proved |

```ada
Net : Keel.Net.W5500.W5500_Handle (Spi_Handle'Access);
...
Keel.Net.W5500.Set_Hardware_Address (Net, MAC, Stat);
Net.Open ((Mode => Static, Address => [192, 168, 1, 50], others => <>),
          Stat);
```

## How it works

- **Frames** (datasheet section 2.2) consist of a 16-bit offset address
  and a control byte (block select, read or write, variable-length
  mode), followed by data. If the SPI handle can hold its chip select
  (`Acquire`, from #9), the header and the data go out as two transfers
  inside one select, and the data moves straight to or from the
  caller's array. Otherwise each frame is copied behind its header,
  256 data bytes at a time.
- **Poll** reads `PHYCFGR.LNK` for the link, then runs the shared
  `Service`. Service reads `Sn_SR` and `Sn_IR` for each socket and
  moves bytes between the chip's buffers and the sockets' buffers
  using `Sn_RX_RSR`, `Sn_RX_RD` and `RECV` on the receive side,
  and `Sn_TX_FSR`, `Sn_TX_WR` and `SEND` on the send side.
- **16-bit registers that the chip updates** (`Sn_TX_FSR`,
  `Sn_RX_RSR`) are read until two readings agree, as the datasheet
  recommends.
- **One SEND at a time per socket:** the next one waits for
  `SEND_OK` (or `TIMEOUT`) in `Sn_IR`.
- **Socket states.** `Sn_SR` values map to `Socket_State`: a TCP
  socket that drops to `SOCK_CLOSED` while connecting fails with
  `Timeout` (`Sn_IR.TIMEOUT`, from an ARP or TCP timeout) or with
  `Connection_Refused` (a RST). After a connection, it is `Closed` if
  the peer sent FIN (`Sn_IR.DISCON`), otherwise `Connection_Reset`.
  `SOCK_CLOSE_WAIT` counts as connected until the peer's last bytes
  are read.
- **Local ports** for outgoing TCP connections come in turn from the
  dynamic range of RFC 6335 (49152 to 65535).
- **Polling bound:** `Sn_CR` and `MR.RST` clear themselves, and the
  datasheet gives no time for that. The backend reads them at most 100
  times, then reports `Io_Error`.

## Phase 1 limits

- Static addressing only. DHCP is `Not_Supported`; the W5500 has no
  DHCP client, and a software one is not in phase 1.
- `INTn` is not used; `Poll` reads the registers.
- The MAC address is the caller's. A locally administered address
  (IEEE 802: bit 1 of the first byte set) suits a bench.

## Proof

`Keel.Net.W5500_Frames` is proved in `tests/net_proof` (level 2, no
check unproved):

- the header fits the frame;
- the control byte is `BSB * 8 + RWB * 4`;
- a valid split is at most 16 KB per direction, and every size is one
  of the six the chip accepts;
- pointer advance is addition modulo 2**16 with the carry dropped (the
  datasheet's `Sn_TX_WR` and `Sn_RX_RD`);
- a parsed UDP length is at most 65,535.

## Tests

`tests/w5500_host` runs the backend through `Keel.Device`'s SPI bus
adapter on a register model of the chip. The model decodes each frame
while the chip select is low, keeps the common and socket registers and
the buffers, and carries out the `Sn_CR` commands. The tests cover:

- `Open`'s checks: no MAC address, DHCP, the wrong `VERSIONR`, a split
  over 16 KB;
- the registers `Open` writes, and the link;
- a TCP connect and its registers;
- sending and receiving across the 16-bit pointer wrap;
- one SEND at a time;
- FIN after the last bytes, refusal, timeout and reset;
- UDP both ways;
- sockets with no buffer are never handed out.

`examples/net_mqtt_w5500_pico2w` runs it on a Pico 2 W.

## References

- WIZnet, *W5500 Datasheet* v1.1.0: the SPI frame (section 2.2), the
  common and socket registers (chapters 3 and 4), reset timing (TRC,
  TPL). <https://docs.wiznet.io/img/products/w5500/W5500_ds_v110e.pdf>
- WIZnet ioLibrary_Driver, `recvfrom`: the 8-byte UDP receive header.
  <https://github.com/Wiznet/ioLibrary_Driver>
- RFC 6335, section 6: the dynamic port range.
  <https://www.rfc-editor.org/rfc/rfc6335>
