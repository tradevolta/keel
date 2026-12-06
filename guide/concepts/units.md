# Units and time

## `Keel.Units`: frequencies, durations, volts, degrees

`Keel.Units` defines four fixed-point types. Each one also accepts a
string literal with its unit, so you can write what you mean:

| Type | Resolution | Literal units | Example |
|---|---|---|---|
| `Hertz` | 1 Hz | `Hz`, `kHz`, `MHz`, `GHz` | `"1 kHz"`, `"12 MHz"` |
| `Micro_Seconds` | 1 us | `us`, `ms`, `s` | `"500 ms"`, `"20 ms"` |
| `Volts` | 1 mV | `mV`, `V` | `"3.3 V"`, `"1650 mV"` |
| `Celsius` | 0.01 degrees | `C` | `"21.5 C"` |

```ada
with Keel.Units; use Keel.Units;

Rate : constant Hertz := "1 kHz";
Wait : constant Micro_Seconds := "20 ms";
```

A literal is digits with an optional fraction (and `_` between digits),
one space, then the unit. The value must fit the type exactly:
`"1.5 us"` is not a `Micro_Seconds` value. Each conversion function has
a precondition (`Is_Hertz`, `Is_Micro_Seconds`, ...), so a malformed
literal is caught where it is used, with assertions on. Numeric literals
still work (`12.0E6`).

The HAL takes these types where it makes sense: a PWM frequency
(`"50 Hz"`), a pulse width (`Micro_Seconds (1_500)`), a DAC voltage.

## `Keel.Time`: Time and Time_Span

Time in Keel is **microseconds**, as 64-bit integers:

- `Keel.Time.Time`: a point in time, microseconds since the time base
  started. It can't wrap in practice (it stops at `Max_Clock`, about
  146 000 years).
- `Keel.Time.Time_Span`: a difference between two times, in
  microseconds; it can be negative.
- `Microseconds (N)` and `Milliseconds (N)` make spans.
- `Time + Time_Span` is a `Time`, and `Time - Time` is a `Time_Span`.
  Adding two `Time`s is not allowed (the compiler rejects it).

```ada
with Keel.Time; use Keel.Time;
with Keel.Time.Bare;

Next : Time := Keel.Time.Bare.Clock;
...
Next := Next + Milliseconds (100);    --  the next deadline
Keel.Time.Bare.Wait_Until (Next);     --  sleep until then
```

!!! tip "Periodic loops that don't drift"
    Add the period to the **last deadline**, not to "now". Then a slow
    iteration doesn't push every later one back. The
    [time page](../hal/time.md) has a complete example.

To print a time in milliseconds, divide it: you need its operators
visible (`use type Keel.Time.Time` or `use Keel.Time`), then
`Time'Image (Keel.Time.Bare.Clock / 1_000)`.
