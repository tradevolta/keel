# Libraries

Above the HAL and the drivers, Keel has a few libraries that most
applications want. Like the drivers, they are written against
signatures, so they work on either board and in host tests.

| Library | Crate | What for |
|---|---|---|
| [Storage](fs.md) | `keel_fs` | SD cards, FAT files, a power-safe key-value store in flash |
| [Command shell](cli.md) | `keel_cli` | Commands over a serial console |
| [Logging](log.md) | `keel_log` | Time-stamped log lines with levels |
| [Graphics](ui.md) | `keel_ui` | Drawing, text and widgets on colour displays |
| [Control and filters](control.md) | `keel_core` | PID control, median and smoothing filters |
| [Parsing and buffers](parsing.md) | `keel_core` | NMEA (GPS), AT replies (modems), ring buffers |
| [Tasking](tasking.md) | `keel_seam_jorvik` | Periodic tasks, events and double buffers on Ada tasks |
| [Testing on the host](testing.md) | `keel_host` | Fake pins and buses to test your code on a PC |
| [Ada Drivers Library](adl.md) | `keel_adl_compat` | Reuse drivers written for the ADL's `hal` crate |
