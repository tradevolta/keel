# book/

One Alire crate per chapter project. Build any of them from its own
directory with `alr build`, or all of them with `tools/ci-build`.

| Crate | Chapter | Runtime |
|---|---|---|
| `ch01_hello_photon` | 1, "Hello, Photon": GP15 LED at 2 Hz | `light_tasking_rp2350` 16.0.0 |
| `ch02_single_step` | 2, "Single-step the blink" (GDB) | `light_tasking_rp2350` 16.0.0 |
| `ch03_rp2350_regs` | 3, hand-written IO_BANK0, PADS_BANK0, SIO and RESETS overlays (library, no main) | any (host or `light_tasking_rp2350`) |
| `ch03_register_playground` | 3, "Register Playground": Ada basics and the overlays in host RAM | host (`gnat_native` 16.1.0) |
| `ch03_gp15_overlay` | 3, the same overlays at the real addresses, blinking GP15 | `light_tasking_rp2350` 16.0.0 |
| `ch04_zero_runtime_blinky` | 4, "Zero-runtime blinky": GP15 with Keel's own startup | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch05_memory_cartographer` | 5, "Memory cartographer": section map, stack high-water mark and a hot loop in SRAM, over RTT | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch06_traffic_light` | 6, "Register-level traffic light": three LEDs through svd2ada registers; `bad/` holds the mask mistakes the types reject | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "runtime"` |
| `ch06_traffic_light_nucleo` | 6, Port it: the same state machine on the NUCLEO-G474RE | `light_stm32g4xx` 16.0.0 |
| `ch07_reaction_time` | 7, "Reaction-time game": two buttons and three lamps through `Keel.GPIO`; `bad/` holds the pin mistakes the compiler rejects | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "runtime"` |
| `ch07_reaction_host` | 7, the same game on `Keel.GPIO.Fake` with a scripted bench and simulated time | host (`gnat_native` 16.1.0) |
| `ch07_reaction_time_nucleo` | 7, Port it: the same game and panel on the NUCLEO-G474RE through `Keel.GPIO.STM32G4` | `light_stm32g4xx` 16.0.0 |
| `ch08_frequency_explorer` | 8, "Frequency explorer": a button walks clk_sys through 12, 48, 150 and 200 MHz; GP21 carries clk_sys / 1000; an INA219 reads the current | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch08_frequency_explorer_nucleo` | 8, Port it: SYSCLK through 16, 48, 150 and 170 MHz, SYSCLK / 16 on PA8 | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch09_volume_knob` | 9, "Rotary encoder volume knob + crash detective": the encoder decoded in the IO_IRQ_BANK0 handler drives an 8-LED bar; a press of the knob calls a null access and the fault reporter explains it | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch09_volume_knob_jorvik` | 9, the same decoding in an Ada protected handler (`Attach_Handler`), the main task blocked on an entry | `light_tasking_rp2350` 16.0.0 |
| `ch09_volume_knob_nucleo` | 9, Port it: the knob on PA0, PA1 and PA4 through EXTI0, 1 and 4, the bar on Arduino D2 to D9 | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch10_mood_light` | 10, "Mood light & servo sweeper": a gamma-corrected RGB fade on PWM slices 0 and 1, an SG92R servo at 50 Hz, a frequency meter on GP7 gated by a TIMER0 alarm; `ANGLE=sweep` (default) or `pot` (Chapter 11) | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch10_mood_light_nucleo` | 10, Port it: the LED on TIM3, the servo on TIM4, TIM2 counting MCO, `Keel.Time.Bare` on SysTick | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch11_battery_monitor` | 11, "Battery & light monitor": VSYS / 3, an LDR, the temperature sensor and a PWM DAC read back, round robin through the FIFO and oversampled; the NUCLEO's sine captured at 10 kS/s; the level on Chapter 9's LED bar | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch11_sine_nucleo` | 11, Port it: a 50 Hz sine on DAC1 (PA4) for the Pico 2 W to sample, and COMP1 comparing a potentiometer with it | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch12_logic_sampler` | 12, "Logic sampler": the ADC at 500 kS/s streamed by DMA channel 0 into an 8 KB ring, a threshold trigger with hysteresis, the capture printed over RTT; first, a benchmark of memcpy against one DMA channel, two chained channels and the bus priority | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch12_sampler_view` | 12, the host's viewer: reads a capture (or a whole console log) and prints a summary and a text plot, and writes an SVG | `gnat_native` 16.1.0 |
| `ch12_dma_bench_nucleo` | 12, Port it: the benchmark on DMA1 channel 1, memory to memory, through `Keel.DMA.STM32G4` | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch13_thermo_strip` | 13, "Thermo-strip": two DS18B20s on a 1-Wire bus run by PIO0's state machine 0 (GP22), their temperatures as a colour gradient on eight WS2812s run by state machine 1 (GP21), both programs written with `Keel.PIO.Assembler` | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch13_thermo_nucleo` | 13, Port it: the same search and DS18B20 driver over a bit-banged bus on PA8 (`Keel.OneWire.Bit_Bang`), temperatures over RTT | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch14_sleepy_sentinel` | 14, "Sleepy sentinel": wakes every 10 s, logs the chip's temperature in POWMAN's scratch words, feeds a 12 s watchdog and waits in the deepest mode the build allows (`Deepest`: `Run`, `Sleep`, `Dormant`, `Power_Down`); a button on GP16 stops the feeding | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch14_current_meter` | 14, a second Pico 2 W reads an INA219 (I2C0, GP4 and GP5) in the first one's supply and prints the mean, least and most current every 10 s | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch14_sleepy_sentinel_nucleo` | 14, Port it: the same program on the IWDG, RCC_CSR and TAMP backup words, reading Chapter 13's DS18B20 on PA8; hang button on PB0 | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch15_keelsh` | 15, "keelsh": a command shell on UART0 (GP0 and GP1, the Debug Probe's UART) with `gpio`, `pwm`, `adc`, `clock`, `reset-reason`, `reboot`, `uart`, `nmea` and `log`; the console runs the way the build says (`UART_Mode`: `Polled`, `Interrupt`, `DMA`) | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch15_keelsh_nucleo` | 15, Port it: the same shell on LPUART1 (PA2 and PA3, the ST-LINK's virtual COM port), by interrupt; LD2, B1 and a PWM output on PB4 | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `ch16_pocket_dashboard` | 16, "Pocket dashboard": a 240×240 ST7789 on SPI1 (GP8 to GP13) shows the time, the chip's temperature and a gauge of the LDR's light, drawn with `keel_ui` into two whole frames and sent by DMA; keelsh's commands plus `screen` and `time` | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `ch16_pocket_dashboard_nucleo` | 16, Port it: the same dashboard on SPI1 through the Arduino header (D8 to D13), at 150 MHz, drawn in ten strips of 24 rows | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch01_weather_station` | Volume 2, 1, "Desk weather station v1": a BME280, an SHT40 and a VEML7700 on one STEMMA QT chain on I2C0 (GP4 and GP5) at 400 kHz, read every 2 s without blocking the shell, the readings on a 128×64 SSD1306 OLED; keelsh's commands plus `sensors` and `i2c` (`scan`, `read`, `write`, `recover`, `fault`, `stats`) | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch01_i2c_target` | Volume 2, 1, the second Pico 2 W as an I2C target at 0x30 on GP4 and GP5: a 256-byte register file with its uptime at 0x10 to 0x13; keelsh's commands plus `target` | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch01_weather_station_nucleo` | Volume 2, 1, Port it: the same station on I2C1 through the Arduino header (D14 and D15), polled | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch02_telemetry_bus` | Volume 2, 2, "Two-node telemetry bus": Chapter 1's station as CAN node 1 through an MCP2515 and TJA1050 module on SPI0 (GP17 to GP21), sending its readings and a heartbeat at 125 kbit/s; keelsh's commands plus `can` | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch02_telemetry_bus_nucleo` | Volume 2, 2, Port it: node 2 on the G474's FDCAN1 (PA11 and PA12) through a 3.3 V transceiver, classic CAN, polled | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch03_macro_pad` | Volume 2, 3, "Macro pad + console": one USB device on the micro-USB socket, a CDC-ACM serial port carrying keelsh and a boot keyboard whose four keys (GP2, GP3, GP6, GP7) send shortcuts; keelsh's commands plus `usb` and `macro`. No Debug Probe UART | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch03_macro_pad_nucleo` | Volume 2, 3, Port it: the same device on the G474's USB peripheral (PA11 and PA12, CN10 pins 14 and 12, through a USB breakout), the keys on D2, D4, D7 and D8 | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch04_sound_meter` | Volume 2, 4, "Sound-level meter & chime": a PDM microphone (GP21, GP22) on PIO0 measured through a CIC filter and A-weighting every 125 ms, shown on Chapter 16's ST7789; a MAX98357A on I2S (GP18 to GP20) chimes when the level reaches the alarm; keelsh's commands plus `meter`, `chime` and `audio` | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch04_sound_meter_nucleo` | Volume 2, 4, Port it: the microphone on I2S2 (PB13, PB15), the amplifier on I2S3 (PC10, PA4, PC12), both at 47 832 Hz | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch05_pipeline` | Volume 2, 5, "Dual-core sensor pipeline": the BME280 and SHT40 sampled every 100 ms by a task on core 0, filtered and drawn on Chapter 16's ST7789 by a task on core 1, with keelsh's `tasks` and `pipe` commands | `light_tasking_rp2350` 16.0.0 (Jorvik, TIMER1 time base), `keel_seam_jorvik`, the chip HAL from `keel_rp2350/src` |
| `v2_ch05_pipeline_nucleo` | Volume 2, 5, Port it: the same two jobs in two tasks on one core with a synthetic sensor, reported over RTT; build-only | `light_tasking_stm32g4xx` 16.0.0, `keel_seam_jorvik` |
| `v2_ch06_motor` | Volume 2, 6, "Speed-controlled motor": TB6612, encoder and PID on Jorvik | `light_tasking_rp2350` 16.0.0 |
| `v2_ch06_motor_nucleo` | Volume 2, 6, Port it: the motor's loop on one core | `light_tasking_stm32g4xx` 16.0.0 |
| `v2_ch07_logger` | Volume 2, 7, "Black-box data logger": microSD FAT log, KV settings in flash, EEPROM calibration | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch07_logger_nucleo` | Volume 2, 7, Port it: the logger with flash and EEPROM; SD is not used (SPI1 cannot reach 400 kHz at 150 MHz) | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch08_proven_sensor` | Volume 2, 8, "Proven sensor": SHT40 and a ring buffer, proved | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch08_proven_sensor_nucleo` | Volume 2, 8, Port it: the same sensor path on the NUCLEO-G474RE | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch09_selftest` | Volume 2, 9, "Self-test": a board that tests itself and keeps crash dumps | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v2_ch09_selftest_nucleo` | Volume 2, 9, Port it: the self-test on the NUCLEO-G474RE | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |
| `v2_ch09_tester` | Volume 2, 9, the test-rig tester Pico | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v3_ch01_blink_console` | Volume 3, 1, blink and console using `keel_boards` | `light_rp2350` 16.0.0, `keel_rp2350.Startup = "keel"` |
| `v3_ch01_blink_console_nucleo` | Volume 3, 1, Port it: blink and console on the NUCLEO-G474RE | `light_stm32g4xx` 16.0.0, `keel_stm32g4.Startup = "keel"` |

`listings/` holds every numbered listing of the book, byte for byte,
as exported by the manuscript build (`listings/INDEX.csv` maps each
listing number to its file).
