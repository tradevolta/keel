# PWM

**What it does.** Pulse-width modulation: a square wave whose duty
cycle you set, for LED brightness, servos, motor speed or (with a
filter) a voltage. `Keel.PWM.Solve` finds the divider and top count for
a frequency within the hardware's limits; `Level_For` and `Width_Level`
turn a duty or a pulse width into a compare level. A counter mode
measures the frequency of a signal.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.PWM.RP2350` | `Keel.PWM.STM32G4` |
| Outputs | 12 slices x 2 pins (A, B); any GPIO maps to one slice channel | TIM3 and TIM4, 4 channels each, on their alternate-function pins |
| Shared setting | both pins of a slice share frequency | the 4 channels of a timer share frequency |
| Limits | `Slice_Limits` | `Timer_Limits` |
| Modes | `Trailing_Edge`, `Phase_Correct` | `Trailing_Edge` |
| Edge counter | `Counter` on a B pin | `Counter` on TIM2 (shared with the encoder) |
| Before use | `Keel.PWM.RP2350.Enable` | (nothing) |

## Main calls

| Call | What it does |
|---|---|
| `Solve (Limits, Clock, "1 kHz", Trailing_Edge, Setting, Stat)` | Divider and top for a frequency; `Not_Supported` if none is close |
| `Claim (Output, Setting, Stat)` (RP2350) / `Claim (Output, Setting, AF, Stat)` (STM32G4) | Take the pin and start its slice/timer |
| `Set_Level (Output, Level)` | Set the compare level |
| `Level_For (Setting, Duty (0.25))` | The level for a duty cycle (0.0 .. 1.0) |
| `Width_Level (Setting, Micro_Seconds (1_500))` | The level for a pulse width (servos) |
| `Setting_Of (Output)` | The setting an output runs with |
| `Counter`: `Start`, `Value`, `Wrapped`, `Stop` | Count rising edges for a frequency meter |

Reference: [Keel.PWM](../reference/keel_core/keel-pwm.md),
[Keel.PWM.RP2350](../reference/keel_rp2350/keel-pwm-rp2350.md),
[Keel.PWM.STM32G4](../reference/keel_stm32g4/keel-pwm-stm32g4.md).

!!! tip "Name clash"
    Both `Keel.PWM` and `Keel.PWM.RP2350` declare something called
    `Output`. With `use` on both, declare
    `subtype Output is Keel.PWM.RP2350.Output;` as the examples do.

## Example: fade an LED and drive a servo (Pico 2 W)

```ada title="examples/docs_pico2w/src/pwm_fade.adb"
--8<-- "examples/docs_pico2w/src/pwm_fade.adb"
```

## Example: NUCLEO-G474RE

TIM3 channel 1 on D5 (PB4) and TIM4 channel 1 on D10 (PB6), both on
alternate function 2.

```ada title="examples/docs_nucleo/src/nucleo_pwm.adb"
--8<-- "examples/docs_nucleo/src/nucleo_pwm.adb"
```
