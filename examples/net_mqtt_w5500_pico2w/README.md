# net_mqtt_w5500_pico2w (experimental)

A Raspberry Pi Pico 2 W with a WIZnet W5500 publishes the RP2350's own
temperature over MQTT every 10 s:

- topic `keel/pico2w/temp`, QoS 1;
- payload CBOR `{"t": hundredths of a degree, "n": count}`.

It uses `Keel.Net.W5500`, `Keel.Net.TCP_Streams`, `Keel.Net.MQTT` and
`Keel.CBOR`. Whenever the link, the TCP connection or the MQTT session
fails, it connects again after 5 s. Progress is printed on
`Keel.Trace`.

```
alr -n build
```

The addresses are constants in `src/mqtt_temp.adb`: the board is
192.168.1.50/24, gateway 192.168.1.1, and the broker 192.168.1.10:1883.
The MAC address 02:4B:45:45:4C:01 is locally administered. Change all
of these for your network, and give each board its own MAC address.

## Wiring

These are the W5500-EVB-Pico's pins, on SPI0 at 20 MHz, mode 0:

| W5500 module | Pico 2 W |
|---|---|
| MISO | GP16 (pin 21) |
| CSn (SCSn) | GP17 (pin 22) |
| SCLK | GP18 (pin 24) |
| MOSI | GP19 (pin 25) |
| RSTn | GP20 (pin 26) |
| INTn | GP21 (pin 27), optional, not used (the backend polls) |
| 3V3 | 3V3(OUT) (pin 36) |
| GND | GND (pin 23) |

The program holds RSTn low for 1 ms, then waits 2 ms before talking to
the chip. The datasheet asks for at least 500 us low (TRC) and up to
1 ms for the PLL to lock (TPL). The W5500 can run at up to 80 MHz;
20 MHz leaves margin for jumper wires.

## Seeing the messages

On the broker machine (Mosquitto 2 needs a listener that allows the
board):

```
# mosquitto.conf
listener 1883 0.0.0.0
allow_anonymous true
```

```
mosquitto -c mosquitto.conf
mosquitto_sub -h 192.168.1.10 -t keel/pico2w/temp -F '%x'
```

Each message is a CBOR map, for example `a2 61 74 19 08 66 61 6e 01`,
which is `{"t": 2150, "n": 1}` (21.50 C).

## Size

Built with gnat_arm_elf 16.1.0, light_rp2350 16.0.0 and
`-Wl,--gc-sections`: text 50680, data 2248, bss 10900 bytes. The bss
includes the two 1 KB socket buffers and the client's two 256-byte
buffers.

Status: this example has been built but not yet run on hardware.
