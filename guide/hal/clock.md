# Clocks

**What it does.** Sets the chip's system clock and the clocks some
peripherals need. Settings are solved from the datasheet's limits by
`Keel.Clock.Solve`, so a PLL setting outside them can't be made.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Clock.RP2350` | `Keel.Clock.STM32G4` |
| At reset | ring oscillator (~11 MHz, imprecise) | HSI16 (16 MHz) |
| Source for the PLL | 12 MHz crystal (`Crystal`) | HSI16 |
| Typical system clock | 12 MHz (crystal) or 150 MHz (pll_sys) | 150 MHz (up to 170 MHz) |
| Extra clocks | `Start_ADC_Clock`, `Start_USB_Clock` (48 MHz from pll_usb), `Start_Peri_Clock` | flash wait states and voltage are set for you |
| Clock out | GP21 (`Start_Clock_Out`) | PA8, SYSCLK / 16 |
| Measure | `Measure_Sys_kHz` (frequency counter) | |

!!! warning "Pico: the flash clock at 150 MHz"
    The RP2350's QSPI flash is clocked at clk_sys divided by the QMI's
    `CLKDIV`. Before raising clk_sys, check that the flash stays at or
    under its 133 MHz rating; the example does.

Things that depend on the clock: set it **first**, then start
`Keel.Time.Bare` (on the STM32G4 SysTick counts SYSCLK), then open
UARTs and SPI (their dividers come from the clock). USB needs clk_sys
above 48 MHz, and audio needs exactly 150 MHz.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Solve (Limits, Source, Target, Exact, Setting, Found)` | `Keel.Clock` | Find PLL dividers for `Target` from `Source`, inside the chip's limits |
| `VCO`, `Post_1`, `Post_2` | `Keel.Clock` | Inspect a solved setting |
| `Start_Crystal (Stat)` | RP2350 | Start the 12 MHz crystal; clk_sys runs from it |
| `Run_From_PLL (Setting, Stat)` | both | Run the system clock from the PLL |
| `Sys_Frequency` | both | What Keel last set the system clock to |
| `Start_ADC_Clock`, `Start_USB_Clock` | RP2350 | 48 MHz for the ADC or USB |
| `Start_Clock_Out` | both | Put the clock on a pin for a scope |
| `Measure_Sys_kHz` | RP2350 | Measure clk_sys against clk_ref |

Reference: [Keel.Clock](../reference/keel_core/keel-clock.md),
[Keel.Clock.RP2350](../reference/keel_rp2350/keel-clock-rp2350.md),
[Keel.Clock.STM32G4](../reference/keel_stm32g4/keel-clock-stm32g4.md).

## Example: 150 MHz on the Pico 2 W

```ada title="examples/docs_pico2w/src/clock_pll.adb"
--8<-- "examples/docs_pico2w/src/clock_pll.adb"
```

## On the NUCLEO

Every NUCLEO example starts the same way; see
[`nucleo_blink`](gpio.md#example-nucleo-g474re):

```ada
Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
if Found then
   Run_From_PLL (Setup, Stat);
end if;
Keel.Time.Bare.Start (Sys_Frequency);
```
