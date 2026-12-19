# keel_net_tls (experimental)

MCU-agnostic TLS 1.2 / 1.3 client stream (`Keel.Net.TLS`) wrapping mbedTLS 3.6.8 LTS over `Keel.Net.Stream.Stream_Handle`.

- **Zero C heap**: uses mbedTLS's static buffer allocator (`MBEDTLS_MEMORY_BUFFER_ALLOC_C`), with a default 96 KB static pool or a caller-supplied pool via `Init_Pool`.
- **Zero OS or MCU coupling**: no BSD sockets, no filesystem, no platform entropy, no libc `time()`/`gmtime_r()`. Entropy and optional wall-clock time plug in through Ada callbacks (`Entropy_Source`, `Clock_Source`).
- **Stream abstraction**: `TLS_Stream` derives from `Keel.Net.Stream.Stream_Handle`, so `Keel.Net.MQTT` and `Keel.Net.HTTP` run unchanged over TLS.
- **Portable C99**: builds cleanly on host (`gnat_native`), ARM Cortex-M (`gnat_arm_elf`), and RISC-V (`gnat_riscv64_elf`).
- **SPARK boundary**: `Keel.Net.TLS_State` is proved free of run-time errors in `tests/net_proof`.
- **Secure element**: `Keel.Net.ATECC608B` talks to an ATECC608B on any `Keel.Device` I2C handle. `Keel.Net.TLS.Use_Secure_Element` registers a PSA Crypto secure-element driver (design section 9.2). A session with `Secure_Element` set binds `Secure_Slot` as an opaque PSA P-256 key; TLS CertificateVerify then signs through `psa_sign_hash` and the attached element. The software `Client_Key` stays empty. Host tests use a model signer; no ATECC608B hardware was present.
- **MCU link**: freestanding `strchr`/`strstr`/`calloc`/`free` so the crate links on the light RP2350 runtime without a C heap.
