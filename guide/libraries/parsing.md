# Parsing and buffers

Three packages in `keel_core` for text and bytes from devices, all in
SPARK.

| Package | What it does |
|---|---|
| `Keel.NMEA` | GPS sentences: `Check` the `$...*hh` checksum (proved against its definition) and get a `Field` by number |
| `Keel.AT_Replies` | The lines a modem (ESP-AT, cellular) answers AT commands with: `Classify` a line as `Ok`, `Error`, `Error_Code`, `Information`, `Unsolicited`, `Prompt`, ...; `Error_Number` for `+CME ERROR: n` |
| `Keel.Ring_Buffers` | A lock-free single-producer, single-consumer ring (proved at SPARK Gold): an interrupt handler pushes, the main loop pops. The UART drivers use it |

## Main calls

| Call | What it does |
|---|---|
| `Keel.NMEA.Check (Line)` | `Valid`, `Too_Long`, `No_Dollar`, `No_Star`, `Bad_Hex`, `Mismatch` |
| `Keel.NMEA.Field (Line, N, First, Last, Found)` | Field N's bounds in `Line` |
| `Keel.AT_Replies.Classify (Line, Command)` | What kind of reply a line is, while `Command` is in progress |
| `package Bytes is new Keel.Ring_Buffers (Character, ' ', Size_Bits => 6)` | A ring of 2**6 = 64 slots |
| `Push`, `Pop`, `Is_Empty`, `Is_Full`, `Length` | Use it |

Reference: [Keel.NMEA](../reference/keel_core/keel-nmea.md),
[Keel.AT_Replies](../reference/keel_core/keel-at_replies.md),
[Keel.Ring_Buffers](../reference/keel_core/keel-ring_buffers.md).

## Example: on your PC

```ada title="examples/docs_host/src/host_parsing.adb"
--8<-- "examples/docs_host/src/host_parsing.adb"
```

On a board, feed `Check` and `Field` with lines read from a
[UART](../hal/uart.md). Field 0 is the sentence's name (`GPGGA`), field
1 the first value after it. The book's `book/ch15_keelsh` has an `nmea`
shell command that checks and splits a sentence you type.
