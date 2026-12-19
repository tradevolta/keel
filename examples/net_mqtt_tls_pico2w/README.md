# net_mqtt_tls_pico2w (experimental)

A Raspberry Pi Pico 2 W joins Wi-Fi, takes a DHCP address, and
publishes the RP2350's own temperature over MQTT on TLS every 10 s:

- topic `keel/pico2w/temp`, QoS 1;
- payload CBOR `{"t": hundredths of a degree, "n": count}`.

It uses `Keel.Net.CYW43`, `Keel.Net.LWIP`, `Keel.Net.TLS` and
`Keel.Net.MQTT`. A certificate that does not verify is
`Security_Error` and the handshake is closed. Progress is printed on
`Keel.Trace`.

```
tools/fetch-cyw43-firmware
alr -n build
```

SSID, key, broker address, hostname and CA PEM are constants in
`src/mqtt_tls.adb`. Change them for your network. The broker is
reached at 192.168.1.10:8883.

## Seeing the messages

Mosquitto with TLS (replace the certificate paths):

```
# mosquitto.conf
listener 8883 0.0.0.0
cafile /path/to/ca.crt
certfile /path/to/server.crt
keyfile /path/to/server.key
require_certificate false
```

```
mosquitto -c mosquitto.conf
mosquitto_sub -h 192.168.1.10 -p 8883 --cafile ca.crt -t keel/pico2w/temp -F '%x'
```

## Size

Built with gnat_arm_elf 16.1.0, light_rp2350 16.0.0 and
`-Wl,--gc-sections`: text 432552, data 4312, bss 172016 bytes. Text
includes the CYW43439 firmware blob; bss includes the lwIP pools, the
96 KB mbedTLS pool and the socket buffers.

Status: this example has been built but not yet run on hardware.
The CYW43439 firmware is fetched at build time and is not committed.
