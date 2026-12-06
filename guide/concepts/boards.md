# Boards and project setup

A Keel program is an Alire crate with an `alire.toml` (what it depends
on), a GPR project file (how to build it) and its Ada sources. This page
explains the parts of both that matter. The
[new application crate](../recipes/new-crate.md) recipe puts them
together step by step.

## The Pico 2 W (RP2350)

```toml title="alire.toml (the parts that matter)"
[[depends-on]]
gnat_arm_elf = "=16.1.0"     # the cross compiler
light_rp2350 = "=16.0.0"     # the runtime: no tasking, small
keel_core = "*"
keel_rp2350 = "*"
keel_rp2350_svd = "*"

[configuration.values]
light_rp2350.Board = "rpi_pico2"   # the Pico 2 W uses the Pico 2's runtime
keel_rp2350.Startup = "keel"       # Keel's own startup code and vector table
```

`light_rp2350.Board = "rpi_pico2"` is right for both the Pico 2 and the
Pico 2 W: they have the same RP2350A chip, crystal and flash size. (The
Pico 2 W's on-board LED is on the wireless chip, which Keel doesn't
drive yet, so the examples use an LED on GP15.)

## The NUCLEO-G474RE (STM32G474)

```toml title="alire.toml (the parts that matter)"
[[depends-on]]
gnat_arm_elf = "=16.1.0"
light_stm32g4xx = "=16.0.0"
keel_core = "*"
keel_stm32g4 = "*"
keel_stm32g4_svd = "*"

[configuration.values]
light_stm32g4xx.MCU_Sub_Family = "G474"
light_stm32g4xx.MCU_Flash_Memory_Size = "E"   # 512 KB
keel_stm32g4.Startup = "keel"
```

## `Startup`: "keel" or "runtime"

Both chip crates have a configuration variable `Startup`:

| Value | What runs at reset | Use it when |
|---|---|---|
| `"runtime"` (the default) | The runtime's startup code and vector table | Your program uses no interrupts of its own |
| `"keel"` | Keel's vector table, reset handler and linker script; on the STM32G4 also Keel's SysTick and HardFault handlers | You use interrupts (`keel_isr_N`), interrupt-driven drivers, or `Keel.Time.Bare` on the STM32G4 |

**Use `"keel"`** unless you have a reason not to. All the examples on
this site do. With `"keel"`, an interrupt handler is a parameterless
library-level procedure exported as `keel_isr_N`, where N is the
interrupt number (see [Interrupts and timers](../hal/interrupts.md)).

## The project file

```ada title="my_app.gpr"
with "config/my_app_config.gpr";
with "runtime_build.gpr";      --  from the runtime crate
with "keel_core.gpr";
with "keel_rp2350.gpr";        --  or keel_stm32g4.gpr

project My_App is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");
   for Source_Dirs use ("src/", "config/");
   for Object_Dir use "obj/" & My_App_Config.Build_Profile;
   for Create_Missing_Dirs use "True";
   for Exec_Dir use "bin";
   for Main use ("my_app.adb");

   package Compiler is
      for Default_Switches ("Ada") use
        My_App_Config.Ada_Compiler_Switches &
        ("-gnat2022", "-ffunction-sections", "-fdata-sections");
   end Compiler;

   package Linker is
      --  Keel's linker script and startup when Startup = "keel"
      for Switches ("Ada") use
        Keel_RP2350.Linker_Switches & ("-Wl,--gc-sections");
   end Linker;
end My_App;
```

Two things to copy exactly:

- **`-gnat2022`**: Keel uses Ada 2022 (square-bracket aggregates,
  user-defined literals such as `"1 kHz"`).
- **`Keel_RP2350.Linker_Switches`** (or `Keel_STM32G4.Linker_Switches`):
  they pick Keel's linker script with `Startup = "keel"` and the
  runtime's otherwise. `--gc-sections` with `-ffunction-sections`
  drops the code you don't call.

## The clock

Each chip starts on a slow internal oscillator. Set the clock first,
then start the time base:

=== "Pico 2 W"

    ```ada
    Keel.Clock.RP2350.Start_Crystal (Stat);            --  12 MHz crystal
    Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);  --  TIMER0 ticks at 1 MHz
    Keel.GPIO.RP2350.Enable;                           --  the GPIO block, once
    ```

    The crystal is enough for most examples. For 150 MHz, see
    [Clocks](../hal/clock.md). USB, audio and the ADC need extra clocks
    that their pages show.

=== "NUCLEO-G474RE"

    ```ada
    Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
    if Found then
       Keel.Clock.STM32G4.Run_From_PLL (Setup, Stat);
    end if;
    Keel.Time.Bare.Start (Keel.Clock.STM32G4.Sys_Frequency);
    ```

    SysTick counts SYSCLK, so start `Keel.Time.Bare` after any clock
    change. There is no GPIO `Enable` on the STM32G4: `Claim` turns a
    port's clock on.

## Board pins used on this site

The examples use the same pins throughout, so you can wire a board once:

| Function | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| LED | GP15 (330 ohm to GND) | LD2 on PA5 (on board) |
| Button | GP16 to GND | B1 on PC13 (on board) |
| I2C | I2C0: SDA GP4, SCL GP5 | I2C1: SDA D14 (PB9), SCL D15 (PB8) |
| SPI | SPI0: SCK GP18, TX GP19, RX GP16, CS GP17; SPI1: SCK GP10, TX GP11, RX GP12 | SPI1: SCK D13 (PA5), MISO D12 (PA6), MOSI D11 (PA7) |
| UART | UART0: TX GP0, RX GP1 (the Debug Probe's UART) | LPUART1: PA2/PA3 (the ST-LINK's virtual COM port) |
| 1-Wire | GP22 (4.7 kohm pull-up) | (see the book's `ch13_thermo_nucleo`) |
| WS2812 | GP21 | |
| Encoder | A GP14, B GP15 | A0 (PA0), A1 (PA1) |
| CAN | MCP2515 on SPI0 | FDCAN1: RX PA11, TX PA12 |
| DAC | (PWM + RC filter) | A2 (PA4) |

Each example's header comment lists exactly what it needs.
