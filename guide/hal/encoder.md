# Quadrature encoder

**What it does.** Counts a rotary encoder or a motor's Hall encoder:
every edge of signals A and B, up one way and down the other, in a
32-bit counter that wraps. The hardware counts, so no edge is missed;
your program reads the count once a period. `Keel.Encoder` (portable,
proved) turns counts into movement across the wrap and a speed over a
window.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Encoder.RP2350` (a PIO state machine) | `Keel.Encoder.STM32G4` (TIM2 in encoder mode) |
| Pins | A on any pin, B on the next (examples: GP14, GP15) | A0 (PA0), A1 (PA1), AF1 |
| Shares | a PIO block's slots and one machine | TIM2, also the PWM edge counter |

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Open (Counter, Stat)` | chip | Claim the pins (with pull-ups) and start counting from 0 |
| `Read (Counter, Now, Stat)` (RP2350) / `Read (Counter)` (STM32G4) | chip | The count now |
| `Moved (Old, Now)` | `Keel.Encoder` | Movement between two reads, across the wrap |
| `Start (Length, Now)`, `Push (Window, Now, Over)` | `Keel.Encoder` | A window of the last N reads |
| `Speed (Movement, Window_Us, Per_Turn)` | `Keel.Encoder` | Speed in tenths of rpm |

Reference: [Keel.Encoder](../reference/keel_core/keel-encoder.md),
[Keel.Encoder.RP2350](../reference/keel_rp2350/keel-encoder-rp2350.md),
[Keel.Encoder.STM32G4](../reference/keel_stm32g4/keel-encoder-stm32g4.md).

## Example: Pico 2 W

```ada title="examples/docs_pico2w/src/encoder_count.adb"
--8<-- "examples/docs_pico2w/src/encoder_count.adb"
```

## Example: NUCLEO-G474RE

```ada title="examples/docs_nucleo/src/nucleo_encoder.adb"
--8<-- "examples/docs_nucleo/src/nucleo_encoder.adb"
```

For closed-loop speed control, see the [TB6612FNG page](../drivers/tb6612.md).
