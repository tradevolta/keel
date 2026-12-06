# Power and sleep

**What it does.** Saves power between jobs. `Keel.Power` (portable,
proved) has the modes and a *policy*: you say how deep the program may
sleep, and `Wait_Until` picks the deepest mode that is worth its
wake-up cost for the time left. Retained words keep a few values
through resets.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Power.RP2350` | `Keel.Power.STM32G4` |
| Modes | `Sleep`, `Dormant`, `Power_Down` (switched core off; restarts from reset) | `Sleep` (Stop, Standby and Shutdown need a wake-up timer Keel doesn't have yet; a policy that allows them waits in Sleep) |
| Wake | TIMER0 alarm, the always-on timer's alarm, a wake pin | SysTick each millisecond |
| Retained words | POWMAN scratch words, kept through everything but power loss | `TAMP_BKP0R`-`TAMP_BKP7R` (8), kept through resets |
| Needs | the [always-on timer](rtc.md) running, then `Initialize` | `Initialize` (opens the backup domain) |

!!! warning "Debugging deep sleep"
    With a debug probe attached, the RP2350's switched core never powers
    down unless POWMAN ignores the debugger: call `Ignore_Debugger`
    (the Pico SDK always does). Expect the probe to lose the core in
    `Dormant` and `Power_Down`; stick to `Sleep` while debugging.

## Main calls

| Call | What it does |
|---|---|
| `Initialize` | Set up the power controller |
| `Set_Policy ((Deepest => Dormant, Wake => Default_Costs))` | How deep the program may go |
| `Wait_Until (Deadline)` | Sleep as deeply as is worth it until `Deadline` |
| `Enter (Mode, Deadline)` | Enter one mode yourself |
| `Retain (I, Value)`, `Retained (I)` | Retained words |
| `Last_Wake`, `Set_Wake_Pin` (RP2350) | Why it woke; a pin that wakes it |

Reference: [Keel.Power](../reference/keel_core/keel-power.md),
[Keel.Power.RP2350](../reference/keel_rp2350/keel-power-rp2350.md),
[Keel.Power.STM32G4](../reference/keel_stm32g4/keel-power-stm32g4.md).

## Example: blink and sleep (Pico 2 W)

```ada title="examples/docs_pico2w/src/power_sleep.adb"
--8<-- "examples/docs_pico2w/src/power_sleep.adb"
```

The NUCLEO's retained words are used in the
[watchdog example](watchdog.md#example-nucleo-g474re-with-a-boot-counter).
