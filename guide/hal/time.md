# Time and the RTT console

## Time: `Keel.Time.Bare`

**What it does.** A clock that counts microseconds from `Start`, and a
`Wait_Until` that sleeps the core until a deadline. Every driver that
waits uses it (through the [seam](../concepts/seams.md)).

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Counter | TIMER0, 64 bits at 1 MHz | SysTick, 1 ms interrupt plus the sub-millisecond count |
| `Start` takes | `Keel.Clock.RP2350.Crystal` | `Keel.Clock.STM32G4.Sys_Frequency` |
| Needs | the crystal started | `Startup = "keel"` (Keel's SysTick handler); restart after a clock change |
| Wake from sleep | TIMER0 alarm 3 | every SysTick |

See [Units and time](../concepts/units.md) for `Time`, `Time_Span`,
`Milliseconds` and `Microseconds`.

### Main calls

| Call | What it does |
|---|---|
| `Start (Tick_Source)` | Start the time base |
| `Clock` | Microseconds since `Start`, a `Keel.Time.Time` |
| `Wait_Until (Deadline)` | Sleep (WFI) until `Deadline`; return at once if it has passed |
| `Is_Started` | Whether `Start` was called |

Reference: [Keel.Time](../reference/keel_core/keel-time.md),
[Keel.Time.Bare (RP2350)](../reference/keel_rp2350/keel-time-bare.md),
[Keel.Time.Bare (STM32G4)](../reference/keel_stm32g4/keel-time-bare.md).

### Example: a periodic loop that doesn't drift

```ada title="examples/docs_pico2w/src/time_periodic.adb"
--8<-- "examples/docs_pico2w/src/time_periodic.adb"
```

## The RTT console: `Keel.Trace`

**What it does.** Prints text to an RTT buffer in RAM that a debug probe
reads (SEGGER Real-Time Transfer). No UART and no pins are needed, and
it works on both boards. If no probe is reading, lines are dropped and
counted rather than blocking your program.
[Getting started](../getting-started.md#6-see-the-output-the-rtt-console)
shows how to read it with OpenOCD.

### Main calls

| Call | What it does |
|---|---|
| `Initialize` | Set up the RTT control block; call first |
| `Put_Line (S)`, `Put (S)` | Write text |
| `Put_Decimal (N)`, `Put_Hex (N)` | Write an `Unsigned_32` |
| `Dropped` | Lines dropped because the buffer was full (no probe reading) |

Reference: [Keel.Trace](../reference/keel_core/keel-trace.md).

### Example

```ada title="examples/docs_pico2w/src/trace_hello.adb"
--8<-- "examples/docs_pico2w/src/trace_hello.adb"
```
