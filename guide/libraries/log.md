# Logging (keel_log)

**What it does.** Log lines with a time stamp, a level and a message,
such as `[     12.345] INFO  adc 0: 1650 mV`, ending in CR LF.

- `Keel.Log`: builds a line (proved free of run-time errors, its length
  known).
- `Keel.Log.Logger`: filters by level and writes lines through a
  procedure you give it, stamped by a clock function you give it.
- `Keel.Log.UART_Sink`: a writer over a console that **drops a whole
  line** rather than wait for room, so logging never stalls your code
  and the console never shows half a line.

## Main calls

| Call | What it does |
|---|---|
| `package Sink is new Keel.Log.UART_Sink (Console)` | A writer on a console |
| `package Log is new Keel.Log.Logger (Sink.Write, Uptime_Ms)` | A logger; `Uptime_Ms` returns milliseconds as `Natural` |
| `Log.Set_Threshold (Keel.Log.Info)` | Drop lines below a level |
| `Log.Debug`, `Log.Info`, `Log.Warn`, `Log.Error`, `Log.Put (Level, Message)` | Log a message (levels `Debug`, `Info`, `Warn`, `Error`) |

Reference: [Keel.Log](../reference/keel_log/keel-log.md),
[Keel.Log.Logger](../reference/keel_log/keel-log-logger.md),
[Keel.Log.UART_Sink](../reference/keel_log/keel-log-uart_sink.md).

## Example

The [command shell example](cli.md#example-a-shell-with-two-commands-pico-2-w)
logs to the same UART as the shell. The logger part, from
`console_io.ads` and `console_io.adb`:

```ada
package Serial is new Keel.Bus.UART.RP2350.Console (Keel.Bus.UART.RP2350.UART0);
package Sink is new Keel.Log.UART_Sink (Serial.Fits);

function Uptime_Ms return Natural;   --  Keel.Time.Bare.Clock / 1_000, wrapped
package Log is new Keel.Log.Logger (Sink.Write, Uptime_Ms);
...
Log.Set_Threshold (Keel.Log.Info);
Log.Info ("shell starting");
```
