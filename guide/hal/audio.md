# Audio

**What it does.** Sound out to an I2S amplifier and in from a PDM
microphone. `Keel.Audio` (portable) has the frames and a signal chain in
SPARK: the CIC filter (PDM bits to PCM), A-weighting, a level meter in
decibels and a tone generator for chimes. The chip packages keep a DMA
ring of two halves going; your program fills (or empties) each half in
time.

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Package | `Keel.Audio.RP2350` (PIO0 and DMA) | `Keel.Audio.STM32G4` (I2S3 out, I2S2 in, DMA1) |
| Rate | exactly 48 kHz, from a 150 MHz clk_sys | close to 48 kHz (`Sample_Rate`): 150 MHz can't make it exactly |
| Speaker | BCLK, LRCLK = BCLK + 1, DIN (examples: GP18, GP19, GP20) | I2S3 pins |
| Half a ring | 1 024 frames, 21.3 ms | |
| Needs | clk_sys at 150 MHz, `Keel.DMA.RP2350.Enable` | |

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Open_Speaker (Clock, Data, Stat)` | chip | Start I2S out |
| `Wants`, `Play (Frames, Whole)` | chip | Is a half free; fill it |
| `Open_Microphone`, `Heard`, `Listen` | chip | PDM in |
| `Strike`, `Next`, `Silence`, `Step_For` | `Keel.Audio.Tone` | A struck tone that dies away |
| `Pack (Left, Right)` | `Keel.Audio` | A stereo frame |
| `Keel.Audio.Level`, `Keel.Audio.Weighting` | | Sound level meters |

Reference: [Keel.Audio](../reference/keel_core/keel-audio.md),
[Keel.Audio.Tone](../reference/keel_core/keel-audio-tone.md),
[Keel.Audio.RP2350](../reference/keel_rp2350/keel-audio-rp2350.md),
[Keel.Audio.STM32G4](../reference/keel_stm32g4/keel-audio-stm32g4.md).

## Example: a chime on a MAX98357A (Pico 2 W)

```ada title="examples/docs_pico2w/src/audio_chime.adb"
--8<-- "examples/docs_pico2w/src/audio_chime.adb"
```

For a microphone and a sound level meter on both boards, see the book's
`book/v2_ch04_sound_meter` and `book/v2_ch04_sound_meter_nucleo`.
