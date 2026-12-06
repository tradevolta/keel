# Watchdog

**What it does.** Resets the chip if your program stops feeding it, so a
hang doesn't last. After any reset, `Last_Cause` tells you why the chip
started: power-on, watchdog, debugger, and so on.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Watchdog.RP2350` | `Keel.Watchdog.STM32G4` |
| Counter | 1 us ticks | IWDG on the ~32 kHz LSI, prescaler 4-256 |
| Longest timeout | about 16.7 s | about 32.7 s |
| Stoppable | yes | no: once started, only a reset stops it |
| Survives the reset | POWMAN and its scratch words | the backup-domain words |

!!! tip "Debugging"
    On both chips, `Start` pauses the watchdog while the debugger halts
    the core (`Pause_On_Debug => True`, the default), so a breakpoint
    doesn't reset the board.

## Main calls

| Call | What it does |
|---|---|
| `Start (Timeout_Ms, Stat)` | Start with a timeout; `Not_Supported` if too long |
| `Feed` | Restart the countdown |
| `Last_Cause` | Why the chip last started (`Keel.Watchdog.Reset_Cause`) |
| `Remaining_us` (RP2350) | Time left before it fires |
| `Force` (RP2350) | Reset now |
| `Fits` | The chip as a `Keel.Watchdog.Signature` |

Reference: [Keel.Watchdog](../reference/keel_core/keel-watchdog.md),
[Keel.Watchdog.RP2350](../reference/keel_rp2350/keel-watchdog-rp2350.md),
[Keel.Watchdog.STM32G4](../reference/keel_stm32g4/keel-watchdog-stm32g4.md).

## Example: Pico 2 W

```ada title="examples/docs_pico2w/src/watchdog_feed.adb"
--8<-- "examples/docs_pico2w/src/watchdog_feed.adb"
```

## Example: NUCLEO-G474RE, with a boot counter

```ada title="examples/docs_nucleo/src/nucleo_watchdog.adb"
--8<-- "examples/docs_nucleo/src/nucleo_watchdog.adb"
```
