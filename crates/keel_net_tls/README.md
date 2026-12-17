# keel_net_tls (experimental)

MCU-agnostic TLS 1.2 / 1.3 client stream (`Keel.Net.TLS`) wrapping mbedTLS 3.6.8 LTS over `Keel.Net.Stream.Stream_Handle`.

- **Zero C heap**: uses mbedTLS's static buffer allocator (`MBEDTLS_MEMORY_BUFFER_ALLOC_C`), with a default 96 KB static pool or a caller-supplied pool via `Init_Pool`.
- **Zero OS or MCU coupling**: no BSD sockets, no filesystem, no platform entropy, no libc `time()`/`gmtime_r()`. Entropy and optional wall-clock time plug in through Ada callbacks (`Entropy_Source`, `Clock_Source`).
- **Stream abstraction**: `TLS_Stream` derives from `Keel.Net.Stream.Stream_Handle`, so `Keel.Net.MQTT` and future `Keel.Net.HTTP` run unchanged over TLS.
- **Portable C99**: builds cleanly on host (`gnat_native`), ARM Cortex-M (`gnat_arm_elf`), and RISC-V (`gnat_riscv64_elf`).
- **SPARK boundary**: `Keel.Net.TLS_State` is proved free of run-time errors in `tests/net_proof`.
