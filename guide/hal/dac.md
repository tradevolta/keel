# DAC

**What it does.** Puts out a voltage. Drivers that need a voltage are
written against `Keel.DAC.Output_Signature`. The STM32G474 has a real
DAC; the RP2350 doesn't, so `Keel.DAC.PWM_Adapter` makes one from a PWM
pin and an RC low-pass filter, and `Keel.DAC.Corner` and `Ripple` help
you size the filter.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.DAC.PWM_Adapter` over `Keel.PWM.RP2350` | `Keel.DAC.STM32G4` |
| Output | any PWM pin, through R and C | DAC1 channel 1, buffered, on A2 (PA4) |
| Resolution | the PWM top count (here about 10 bits at 100 kHz) | 12 bits |
| Range | 0 to 3.3 V, with ripple | 0 to VREF+: 3.25 V with JP8 on [1-2] as shipped, 3.3 V on [2-3] |

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Set (Output, Volts)` | `Keel.DAC.PWM_Adapter` instance, `Keel.DAC.STM32G4` | Set the voltage |
| `Claim (Output, Stat)` | `Keel.DAC.STM32G4` | Take PA4 and start the DAC |
| `Set_Code`, `Code_For` | `Keel.DAC.STM32G4` | Raw 12-bit codes |
| `Corner (R, C)`, `Ripple (Supply, F, R, C)` | `Keel.DAC` | Size an RC filter |
| `PWM_Level (Setting, Supply, V)` | `Keel.DAC` | The PWM level for a voltage |

Reference: [Keel.DAC](../reference/keel_core/keel-dac.md),
[Keel.DAC.PWM_Adapter](../reference/keel_core/keel-dac-pwm_adapter.md),
[Keel.DAC.STM32G4](../reference/keel_stm32g4/keel-dac-stm32g4.md).

## Example: a PWM DAC (Pico 2 W)

```ada title="examples/docs_pico2w/src/dac_pwm.adb"
--8<-- "examples/docs_pico2w/src/dac_pwm.adb"
```

## Example: the real DAC (NUCLEO-G474RE)

```ada title="examples/docs_nucleo/src/nucleo_dac.adb"
--8<-- "examples/docs_nucleo/src/nucleo_dac.adb"
```
