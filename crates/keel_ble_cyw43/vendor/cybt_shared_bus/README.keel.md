Vendored from Raspberry Pi pico-sdk
`src/rp2_common/pico_cyw43_driver/cybt_shared_bus/` (BSD-3-Clause).

These four files implement `cyw43_btbus_init`, `cyw43_btbus_read` and
`cyw43_btbus_write`, which the cyw43-driver declares and does not
define. Keel compiles them with `CYBT_CORRUPTION_TEST` left at the
upstream default and provides `panic` and `cyw43_malloc` /
`cyw43_free` in `src/keel_ble_cyw43_port.c` so the download path uses
static buffers.

Fetched from pico-sdk master on 2027-01-01. SHA-256:

- cybt_shared_bus.c
  61ef6cafaeea33f87c219ee3ff9fa298c800cbe91f9976c751740487576444ef
- cybt_shared_bus_driver.c
  0e826a6cc5129c588c6a85ac1176ef74bdd3c8722d28793bb0619cf92b879c4e
- cybt_shared_bus_driver.h
  c65edbb4152de9f78ceebebf1e0e306638c769387e1d6c2ef7836d35bbcea37d
- cybt_logging.h
  faffa0c3c702183b7cbd9a87bf650e615449fe0b0de69fa88c1c864a4c5f1e88
