# ADC

**What it does.** Reads analog voltages. `Keel.ADC` (portable, proved)
turns codes into `Volts` through any divider, oversamples for extra
bits, and turns a diode sensor's voltage into `Celsius`. The RP2350
package reads one input, captures a block from several inputs at a
rate, or streams into a DMA ring.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.ADC.RP2350` | not in Keel 0.7.0 |
| Resolution | 12 bits, 3.3 V reference | |
| Inputs | GP26-GP29 (channels 0-3) and the temperature sensor (4) | |
| Capture rate | 733 Hz to 500 kHz in all | |
| Needs | `Start_ADC_Clock` (48 MHz from pll_usb), `Keel.GPIO.RP2350.Enable` | |

!!! note "Pico 2 W pins"
    On the Pico 2 W, GP29 is shared with the wireless chip. Use
    GP26-GP28 for your own circuit.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Enable (Stat)`, `Disable` | RP2350 | Power the ADC up or down |
| `Claim (Channel, Stat)` | RP2350 | Make a pin (or the sensor) an input |
| `Read (Channel, Value, Stat)` | RP2350 | One conversion, 2 us |
| `Capture (Inputs, Rate, Samples, Errors, Stat)` | RP2350 | Fill an array, round robin over inputs |
| `Start_Stream`, `Stop_Stream` | RP2350 | Stream into a DMA ring |
| `To_Volts (Converter, Code, K)` | `Keel.ADC` | A code as `Volts` |
| `Samples_For (K)`, `Oversample (Converter, Total, K)` | `Keel.ADC` | K extra bits from 4**K samples |
| `Temperature (Sensor, Volts)` | `Keel.ADC` | The on-chip sensor in `Celsius` |

`Converter` and `Sensor` in `Keel.ADC.RP2350` describe the RP2350's
ADC and sensor for these functions.

Reference: [Keel.ADC](../reference/keel_core/keel-adc.md),
[Keel.ADC.RP2350](../reference/keel_rp2350/keel-adc-rp2350.md).

## Example: a potentiometer and the chip's temperature (Pico 2 W)

```ada title="examples/docs_pico2w/src/adc_read.adb"
--8<-- "examples/docs_pico2w/src/adc_read.adb"
```
