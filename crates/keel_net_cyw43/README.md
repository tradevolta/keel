# keel_net_cyw43: Pico 2 W CYW43439 as a Keel.Net.Link (experimental)

**Experimental.** It is not part of Keel's API, not covered by the 1.0
freeze, not published to Alire, and may change or be removed.

Part of phase 2 of
[docs/design/iot-networking.md](../../docs/design/iot-networking.md).
`Keel.Net.CYW43.CYW43_Handle` is a `Keel.Net.Link`: `Send_Frame`,
`Receive_Frame`, `Hardware_Address_Of`, `Is_Up`. lwIP
(`keel_net_lwip`) runs over it unchanged. All RP2350 and CYW43 glue
lives here.

| Package | What it is | SPARK |
|---|---|---|
| `Keel.Net.CYW43` | `Open`, `Join`, `Leave`, `Service`, the four `Link_Handle` operations | no (C driver, RP2350 GPIO) |
| `Keel.Net.CYW43_Frames` | SSID and key lengths, frame bounds, locally administered MAC | yes, proved |

The C driver is [cyw43-driver](https://github.com/georgerobotics/cyw43-driver)
2.0 (MIT), vendored under `vendor/cyw43-driver/`, with `CYW43_LWIP=0`
so it never touches lwIP. The gSPI bus is bit-banged on the Pico 2 W
pins WL_ON GP23, DATA/IRQ GP24, CS GP25, CLK GP29.

The CYW43439 firmware blobs have their own redistribution terms
([LICENSING.md](../../LICENSING.md)) and are **not** committed. Fetch
them before building:

```
tools/fetch-cyw43-firmware
```

```ada
Link : aliased Keel.Net.CYW43.CYW43_Handle;
Net  : Keel.Net.LWIP.LWIP_Handle (Link'Access);
...
Link.Open (Stat);
Link.Join ("ssid", "password", Stat);
loop
   Link.Service (Stat);
   exit when Link.Is_Up;
end loop;
Net.Open ((Mode => DHCP, others => <>), Stat);
```

Status: built for the Pico 2 W; not yet run on hardware.
