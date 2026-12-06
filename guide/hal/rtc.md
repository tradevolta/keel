# Real-time clock

**What it does.** Keeps the date and time. `Keel.RTC` (portable, proved)
is a calendar over 400 years of milliseconds: `Join` turns a
`Date_Time` into milliseconds and `Split` back. On the RP2350 the clock
is the **always-on timer**, which keeps counting through sleep, dormant,
power down and watchdog resets.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.RTC.RP2350` | not in Keel 0.7.0 |
| Counter | 64-bit milliseconds in POWMAN's always-on domain | |
| Source | 32.768 kHz LPOSC, or the crystal while awake (`Use_Crystal`) | |
| Alarm | `Set_Alarm`, wakes from sleep, dormant and power down | |
| Lost on | power loss (no battery on the Pico) | |

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Running` | RP2350 | Already counting (since power-on)? |
| `Start (Milliseconds)` | RP2350 | Start counting from a time |
| `Now`, `Set` | RP2350 | Read and set the time, in milliseconds |
| `Use_Crystal`, `Use_LPOSC` | RP2350 | Choose the tick source |
| `Set_Alarm`, `Clear_Alarm`, `Alarm_Fired` | RP2350 | The alarm |
| `Join (Date_Time)`, `Split (Milliseconds)` | `Keel.RTC` | Calendar conversions |

Reference: [Keel.RTC](../reference/keel_core/keel-rtc.md),
[Keel.RTC.RP2350](../reference/keel_rp2350/keel-rtc-rp2350.md).

## Example: Pico 2 W

```ada title="examples/docs_pico2w/src/rtc_calendar.adb"
--8<-- "examples/docs_pico2w/src/rtc_calendar.adb"
```
