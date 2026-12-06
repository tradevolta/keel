# Interrupts and timers

**What it does.** `Keel.Interrupts` enables, disables and prioritises
interrupts in the NVIC. A handler is an ordinary library-level Ada
procedure exported as `keel_isr_N`. On the RP2350, `Keel.Timer.RP2350`
gives you TIMER0's hardware alarms.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Interrupts` (in `keel_rp2350`) | `Keel.Interrupts` (in `keel_stm32g4`) |
| Interrupts | 52 (0 .. 51); some are named, such as `IO_IRQ_BANK0` (21) | 102 (0 .. 101) |
| Priority | 16 levels, 0 most urgent | 16 levels, 0 most urgent |
| Hardware alarms | `Keel.Timer.RP2350`: alarms 0-2 (3 is the time base's), up to ~71 minutes ahead | no alarm package; use `Keel.Time.Bare` |
| Needs | `Startup = "keel"` | `Startup = "keel"` |

## Writing a handler

1. Put the handler in a **library-level package** (not inside your main
   procedure), together with anything it shares with the program.
2. Export it with the interrupt's number:

    ```ada
    procedure Handler
      with Export, Convention => C, External_Name => "keel_isr_21";
    ```

3. In the program: set a priority, clear anything pending, enable it.
4. Keep the handler short. Signal a `Keel.Sync.Bare.Event` and let the
   program do the work after `Wait`.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Set_Priority (IRQ, P)` | `Keel.Interrupts` | Set a priority |
| `Enable (IRQ)`, `Disable (IRQ)` | `Keel.Interrupts` | Turn it on or off in the NVIC |
| `Clear_Pending`, `Set_Pending`, `Is_Pending` | `Keel.Interrupts` | The pending bit |
| `Signal (Event)`, `Wait (Event)` | `Keel.Sync.Bare` | Handler to program, sleeping with WFI |
| `Claim (Alarm, Stat)` | `Keel.Timer.RP2350` | Take alarm N (0-2) |
| `Set (Alarm, At_Time)` | `Keel.Timer.RP2350` | Fire at a `Keel.Time.Time` |
| `Acknowledge (Alarm)`, `Cancel`, `Is_Armed` | `Keel.Timer.RP2350` | In the handler; cancel; check |

Reference: [Keel.Interrupts (RP2350)](../reference/keel_rp2350/keel-interrupts.md),
[Keel.Interrupts (STM32G4)](../reference/keel_stm32g4/keel-interrupts.md),
[Keel.Timer.RP2350](../reference/keel_rp2350/keel-timer-rp2350.md),
[Keel.Sync.Bare](../reference/keel_rp2350/keel-sync-bare.md).

## Example: a GPIO edge interrupt (Pico 2 W)

The handler package:

```ada title="examples/docs_pico2w/src/edge_watch.ads"
--8<-- "examples/docs_pico2w/src/edge_watch.ads"
```

```ada title="examples/docs_pico2w/src/edge_watch.adb"
--8<-- "examples/docs_pico2w/src/edge_watch.adb"
```

The program:

```ada title="examples/docs_pico2w/src/gpio_edges.adb"
--8<-- "examples/docs_pico2w/src/gpio_edges.adb"
```

## Example: a hardware alarm (Pico 2 W)

```ada title="examples/docs_pico2w/src/alarm_tick.ads"
--8<-- "examples/docs_pico2w/src/alarm_tick.ads"
```

```ada title="examples/docs_pico2w/src/alarm_tick.adb"
--8<-- "examples/docs_pico2w/src/alarm_tick.adb"
```

```ada title="examples/docs_pico2w/src/timer_alarm.adb"
--8<-- "examples/docs_pico2w/src/timer_alarm.adb"
```
