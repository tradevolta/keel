# UART

**What it does.** Asynchronous serial: talk to a PC terminal, a GPS, a
modem. `Keel.Bus.UART` (portable) solves the baud-rate divider and
defines frame formats and the console signature that the shell and the
logger use. The chip packages run polled, by interrupt (with 256-byte
rings) or, on the RP2350, receiving by DMA.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Bus.UART.RP2350` | `Keel.Bus.UART.STM32G4` |
| Ports | `UART0`, `UART1` on valid pin pairs (UART0 TX GP0, RX GP1 is the Debug Probe's UART) | `LPUART1` on PA2/PA3, the ST-LINK's virtual COM port |
| Modes | `Polled`, `Interrupt`, DMA receive | `Polled`, `Interrupt` |
| FIFO | 32 deep | 8 deep |
| Needs | `Keel.GPIO.RP2350.Enable`; the clock set first | the clock set first |

## Main calls

| Call | What it does |
|---|---|
| `Open (Port, TX, RX, Baud, Stat, F => Eight_N_One, How => Interrupt)` (RP2350) | Open with pins, rate, format, mode |
| `Open (LPUART1, Baud, Stat)` (STM32G4) | The same, pins fixed |
| `Write (Port, S)` | Send a string; waits only if the ring/FIFO is full |
| `Read (Port, C, Got)` | Take one character if there is one; never waits |
| `Space`, `Flush` | Room to send; wait until all is sent |
| `Divisor_Of`, `Statistics` | The divider in use; counts of errors and overruns |
| `Console (Port).Fits` | The port as a `Keel.Bus.UART.Text_Signature`, for the shell and log |

Reference: [Keel.Bus.UART](../reference/keel_core/keel-bus-uart.md),
[Keel.Bus.UART.RP2350](../reference/keel_rp2350/keel-bus-uart-rp2350.md),
[Keel.Bus.UART.STM32G4](../reference/keel_stm32g4/keel-bus-uart-stm32g4.md).

## Example: echo in capitals (Pico 2 W)

Connect a Raspberry Pi Debug Probe's UART to GP0/GP1, or a 3.3 V USB
serial adapter (TX to GP1, RX to GP0, GND to GND).

```ada title="examples/docs_pico2w/src/uart_echo.adb"
--8<-- "examples/docs_pico2w/src/uart_echo.adb"
```

## Example: the virtual COM port (NUCLEO-G474RE)

Nothing to wire: LPUART1 goes to the ST-LINK's USB.

```ada title="examples/docs_nucleo/src/nucleo_uart.adb"
--8<-- "examples/docs_nucleo/src/nucleo_uart.adb"
```
