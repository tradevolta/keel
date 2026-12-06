# GPIO

**What it does.** Digital pins: drive an output high or low, read an
input with a pull-up or pull-down, and latch edges for an interrupt.
Each pin object has one owner, and a portable debouncer cleans up
buttons.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.GPIO.RP2350` | `Keel.GPIO.STM32G4` |
| Pins | bank 0, `Output_Pin (15)` | ports A-G, `Output_Pin (A, 5)` |
| Before use | `Keel.GPIO.RP2350.Enable` once | nothing: `Claim` starts the port's clock |
| Drive strength | `Drive => Drive_2mA .. Drive_12mA` on `Claim` | slew rate |
| Open drain | (use PIO / 1-Wire) | `Claim_Open_Drain`, `Sense` |
| Edges | `Watch`, `Seen`, `Acknowledge` (IO_IRQ_BANK0, IRQ 21) | `Watch`, `Pending`, `Acknowledge` (EXTI) |

!!! warning "RP2350 A2 pull-downs"
    The RP2350 A2 stepping has an erratum (RP2350-E9) on input
    pull-downs; Keel's fake refuses `Pull_Down` to model it. Prefer
    a pull-up and a button to GND, as the examples do.

## Main calls

| Call | What it does |
|---|---|
| `Claim (Pin, Config, Stat)` | Take the pin. Outputs take `(Initial => Low, Slew => Slow)`, inputs `(Bias => Pull_Up)`. `In_Use` if it has an owner |
| `Set (Pin, High)` / `Get (Pin)` | Drive an output / read an input |
| `Driven (Pin)` | What an output drives now |
| `Release (Pin)` | Give the pin back |
| `Watch (Pin, (Falling => True, Rising => False))` | Latch edges and raise the bank's interrupt |
| `Seen` / `Pending`, `Acknowledge` | Read and clear latched edges in the handler |
| `Keel.GPIO.Debounce`: `Reset`, `Sample`, `Stable` | Debounce over N samples (portable, proved) |
| `Is_Active (Level, Active_Low)` | Is a level "pressed" or "lit" for the wiring |

Portable types (`Level`, `Pull`, `Output_Config`, `Input_Config`,
`Polarity`) are in `Keel.GPIO`; drivers take pins through
`Keel.GPIO.Output_Signature` and `Input_Signature`.

Reference: [Keel.GPIO](../reference/keel_core/keel-gpio.md),
[Keel.GPIO.RP2350](../reference/keel_rp2350/keel-gpio-rp2350.md),
[Keel.GPIO.STM32G4](../reference/keel_stm32g4/keel-gpio-stm32g4.md),
[Keel.GPIO.Debounce](../reference/keel_core/keel-gpio-debounce.md).

## Example: blink (Pico 2 W)

```ada title="examples/docs_pico2w/src/gpio_blink.adb"
--8<-- "examples/docs_pico2w/src/gpio_blink.adb"
```

## Example: a debounced button (Pico 2 W)

```ada title="examples/docs_pico2w/src/gpio_button.adb"
--8<-- "examples/docs_pico2w/src/gpio_button.adb"
```

## Example: NUCLEO-G474RE

Blink LD2 while the blue button is up. Note the port letter in the pin
and the NUCLEO clock setup.

```ada title="examples/docs_nucleo/src/nucleo_blink.adb"
--8<-- "examples/docs_nucleo/src/nucleo_blink.adb"
```

Edge interrupts are on the [interrupts page](interrupts.md).
