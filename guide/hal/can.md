# CAN

**What it does.** Controller Area Network, the robust two-wire bus of
cars and machines. `Keel.Bus.CAN` (portable) has identifiers (standard
11-bit and extended 29-bit), frames, the error states, a proved bit
timing solver and the controller signature. Classic CAN (not CAN FD).

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Controller | an MCP2515 module on SPI (`Keel.Drivers.MCP2515`) | FDCAN1 (`Keel.Bus.CAN.STM32G4`) |
| Pins | SPI0: SCK GP18, SI GP19, SO GP20, CS GP17 | RX PA11, TX PA12 (CN10 pins 14 and 12), AF9 |
| Clock | the module's crystal (8 MHz typical) | the board's 24 MHz HSE |
| Filters | none: every frame is received | none |
| Modes | `Normal`, `Loopback`, listen-only | `Normal`, `Loopback` (internal), `Show_On_Pin` |

Both need a **CAN transceiver** (the MCP2515 modules have a TJA1050 or
similar; for the NUCLEO, an SN65HVD230 board) and a bus terminated with
120 ohm at each end. **Loopback** needs neither: the controller hears
its own frames, as in both examples.

!!! warning "NUCLEO: CAN or USB"
    FDCAN1 and the USB device use the same pins, PA11 and PA12. A
    program can use one or the other.

## Main calls

| Call | What it does |
|---|---|
| `Open (Bus, Rate, Run, Result)` (STM32G4) / `MCP2515.Start (Chip, Device, Crystal, Rate, Run, Stat)` | Start at a bit rate |
| `Send (Bus, Frame, Stat)` | Queue a frame; `Full` if no room |
| `Receive (Bus, Frame, Got)` | Take the oldest frame, if any |
| `Check (Bus, Health)` | Error counters and state (`Error_Active`, `Error_Passive`, `Bus_Off`) |
| `Restart (Bus)` | Recover from bus-off |
| `Std (16#123#)`, `Ext (16#18FF_1234#)` | Identifiers |

Reference: [Keel.Bus.CAN](../reference/keel_core/keel-bus-can.md),
[Keel.Bus.CAN.STM32G4](../reference/keel_stm32g4/keel-bus-can-stm32g4.md),
[Keel.Drivers.MCP2515](../reference/keel_drivers/keel-drivers-mcp2515.md).

## Example: FDCAN1 in loopback (NUCLEO-G474RE)

```ada title="examples/docs_nucleo/src/nucleo_can.adb"
--8<-- "examples/docs_nucleo/src/nucleo_can.adb"
```

## Example: an MCP2515 on the Pico 2 W

See the [MCP2515 driver page](../drivers/mcp2515.md).
