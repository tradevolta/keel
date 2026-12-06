# HAL components

Each page covers one part of the chip: what it does, which boards
support it and with what limits, its main calls, and a complete example
program. The examples are built by CI from `examples/docs_pico2w`,
`examples/docs_nucleo` and `examples/docs_host`; see
[Getting started](../getting-started.md) to build and flash them.

## Board support

| Component | Pico 2 W (RP2350) | NUCLEO-G474RE (STM32G474) |
|---|---|---|
| [Clocks](clock.md) | crystal, pll_sys, clk_adc, clk_usb, clock out, frequency counter | HSI16, PLL, clock out (MCO) |
| [Time](time.md) | TIMER0, 1 us | SysTick, 1 us (needs `Startup = "keel"`) |
| [RTT console](time.md#the-rtt-console-keeltrace) | yes | yes |
| [GPIO](gpio.md) | bank 0, edges | ports A-G, edges, open drain |
| [Interrupts and timers](interrupts.md) | NVIC, TIMER0 alarms 0-2 | NVIC (no alarm package) |
| [PWM](pwm.md) | 12 slices, edge counter | TIM3, TIM4 outputs; TIM2 edge counter |
| [ADC](adc.md) | 12-bit, GP26-GP29, temperature sensor, capture, DMA stream | not yet |
| [DAC](dac.md) | PWM + RC filter (`Keel.DAC.PWM_Adapter`) | DAC1 channel 1 on PA4 |
| [DMA](dma.md) | 16 channels | DMA1, 8 channels |
| [PIO](pio.md) | 3 blocks, 12 state machines, assembler | (no PIO) |
| [UART](uart.md) | UART0/1: polled, interrupt, DMA receive | LPUART1: polled, interrupt |
| [I2C](i2c.md) | I2C0/1 by interrupt, target mode, bus clear | I2C1 polled, bus clear |
| [SPI](spi.md) | SPI0/1, DMA streams | SPI1, DMA streams |
| [CAN](can.md) | via an MCP2515 on SPI | FDCAN1 (classic CAN) |
| [1-Wire](onewire.md) | on PIO | bit-banged on an open-drain pin |
| [USB device](usb.md) | micro-USB socket, CDC serial, HID keyboard | PA11/PA12 (needs a breakout cable) |
| [Quadrature encoder](encoder.md) | PIO | TIM2 encoder mode |
| [Watchdog](watchdog.md) | watchdog, reset reason | IWDG, reset reason |
| [Power and sleep](power.md) | sleep, dormant, power down, retained words | sleep, retained words |
| [Real-time clock](rtc.md) | always-on timer, calendar, alarm | not yet |
| [Flash](flash.md) | QSPI flash region | bank 2 pages |
| [Audio](audio.md) | I2S out, PDM in (PIO) | I2S3 out, PDM in on I2S2 |

"Not yet" means Keel 0.7.0 has no package for it on that chip. Use the
book's projects (`book/*_nucleo`) as the reference for each NUCLEO port.

## How the pages are laid out

- **What it does**, in a few lines.
- **Boards and limits**: what works where, and the catches.
- **Main calls**: the operations you will use, with the package they
  are in. The link to the API reference shows the exact spec with every
  contract.
- **Example**: a complete program. The pins it uses are in its header
  comment; parts that are specific to one board are marked.
