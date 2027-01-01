# The book and its projects

Keel is built chapter by chapter alongside the book *Bare Metal to
Cloud with Ada*. Every chapter's project is a complete Alire crate in
the repository's [`book/`](https://github.com/tradevolta/keel/tree/main/book) folder, and
[`book/README.md`](https://github.com/tradevolta/keel/blob/main/book/README.md)
lists them all with their boards and runtimes. They are bigger,
real-world versions of the short examples in this guide.

Build any of them from its own folder:

```sh
cd keel/book/ch10_mood_light
alr build
```

Each Pico 2 W project from Chapter 6 on has a `_nucleo` twin that
ports it to the NUCLEO-G474RE.

## Find a project by topic

| Topic | Projects |
|---|---|
| Startup, linker, RTT | [ch01_hello_photon](https://github.com/tradevolta/keel/tree/main/book/ch01_hello_photon), [ch04_zero_runtime_blinky](https://github.com/tradevolta/keel/tree/main/book/ch04_zero_runtime_blinky), [ch05_memory_cartographer](https://github.com/tradevolta/keel/tree/main/book/ch05_memory_cartographer) |
| Registers (SVD) | [ch03_gp15_overlay](https://github.com/tradevolta/keel/tree/main/book/ch03_gp15_overlay), [ch06_traffic_light](https://github.com/tradevolta/keel/tree/main/book/ch06_traffic_light) |
| GPIO | [ch07_reaction_time](https://github.com/tradevolta/keel/tree/main/book/ch07_reaction_time), [ch07_reaction_host](https://github.com/tradevolta/keel/tree/main/book/ch07_reaction_host) (on the host) |
| Clocks | [ch08_frequency_explorer](https://github.com/tradevolta/keel/tree/main/book/ch08_frequency_explorer) |
| Interrupts, encoder, fault reports | [ch09_volume_knob](https://github.com/tradevolta/keel/tree/main/book/ch09_volume_knob), [ch09_volume_knob_jorvik](https://github.com/tradevolta/keel/tree/main/book/ch09_volume_knob_jorvik) |
| PWM, timer alarms | [ch10_mood_light](https://github.com/tradevolta/keel/tree/main/book/ch10_mood_light) |
| ADC, DAC | [ch11_battery_monitor](https://github.com/tradevolta/keel/tree/main/book/ch11_battery_monitor), [ch11_sine_nucleo](https://github.com/tradevolta/keel/tree/main/book/ch11_sine_nucleo) |
| DMA | [ch12_logic_sampler](https://github.com/tradevolta/keel/tree/main/book/ch12_logic_sampler), [ch12_dma_bench_nucleo](https://github.com/tradevolta/keel/tree/main/book/ch12_dma_bench_nucleo) |
| PIO, 1-Wire, WS2812 | [ch13_thermo_strip](https://github.com/tradevolta/keel/tree/main/book/ch13_thermo_strip), [ch13_thermo_nucleo](https://github.com/tradevolta/keel/tree/main/book/ch13_thermo_nucleo) |
| Power, watchdog | [ch14_sleepy_sentinel](https://github.com/tradevolta/keel/tree/main/book/ch14_sleepy_sentinel), [ch14_current_meter](https://github.com/tradevolta/keel/tree/main/book/ch14_current_meter) |
| UART, command shell | [ch15_keelsh](https://github.com/tradevolta/keel/tree/main/book/ch15_keelsh), [ch15_keelsh_nucleo](https://github.com/tradevolta/keel/tree/main/book/ch15_keelsh_nucleo) |
| SPI display, UI | [ch16_pocket_dashboard](https://github.com/tradevolta/keel/tree/main/book/ch16_pocket_dashboard) |
| I2C sensors, I2C target | [v2_ch01_weather_station](https://github.com/tradevolta/keel/tree/main/book/v2_ch01_weather_station), [v2_ch01_i2c_target](https://github.com/tradevolta/keel/tree/main/book/v2_ch01_i2c_target) |
| CAN | [v2_ch02_telemetry_bus](https://github.com/tradevolta/keel/tree/main/book/v2_ch02_telemetry_bus), [v2_ch02_telemetry_bus_nucleo](https://github.com/tradevolta/keel/tree/main/book/v2_ch02_telemetry_bus_nucleo) |
| USB | [v2_ch03_macro_pad](https://github.com/tradevolta/keel/tree/main/book/v2_ch03_macro_pad) |
| Audio | [v2_ch04_sound_meter](https://github.com/tradevolta/keel/tree/main/book/v2_ch04_sound_meter) |
| Tasking | [v2_ch05_pipeline](https://github.com/tradevolta/keel/tree/main/book/v2_ch05_pipeline), [v2_ch05_pipeline_nucleo](https://github.com/tradevolta/keel/tree/main/book/v2_ch05_pipeline_nucleo) |
| Motor control | [v2_ch06_motor](https://github.com/tradevolta/keel/tree/main/book/v2_ch06_motor), [v2_ch06_motor_nucleo](https://github.com/tradevolta/keel/tree/main/book/v2_ch06_motor_nucleo) |
| Storage, logging | [v2_ch07_logger](https://github.com/tradevolta/keel/tree/main/book/v2_ch07_logger), [v2_ch07_logger_nucleo](https://github.com/tradevolta/keel/tree/main/book/v2_ch07_logger_nucleo) |
| Proven sensor | [v2_ch08_proven_sensor](https://github.com/tradevolta/keel/tree/main/book/v2_ch08_proven_sensor), [v2_ch08_proven_sensor_nucleo](https://github.com/tradevolta/keel/tree/main/book/v2_ch08_proven_sensor_nucleo) |
| Self-test, HIL | [v2_ch09_selftest](https://github.com/tradevolta/keel/tree/main/book/v2_ch09_selftest), [v2_ch09_tester](https://github.com/tradevolta/keel/tree/main/book/v2_ch09_tester) |
| Boards, blink and console | [v3_ch01_blink_console](https://github.com/tradevolta/keel/tree/main/book/v3_ch01_blink_console), [v3_ch01_blink_console_nucleo](https://github.com/tradevolta/keel/tree/main/book/v3_ch01_blink_console_nucleo) |

## Chapter tags

The repository is tagged at each chapter, so a project always rebuilds
the way the book shows it. To see the code as a chapter left it:

```sh
git tag --list 'ed1-*'    # one tag per chapter: ed1-ch01 ... ed1-v3-ch01
git checkout ed1-ch10
```

The main branch is always the newest Keel, which is what this guide
describes.
