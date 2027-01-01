/* SPDX-License-Identifier: Apache-2.0 */
/* Port of cyw43-driver to Keel BLE on the Pico 2 W. Bluetooth HCI
 * over the shared gSPI bus. No pico-sdk, no lwIP, no heap.
 */
#ifndef KEEL_BLE_CYW43_CONFIGPORT_H
#define KEEL_BLE_CYW43_CONFIGPORT_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <assert.h>

#ifndef MIN
#define MIN(a, b) ((a) < (b) ? (a) : (b))
#endif
#ifndef MAX
#define MAX(a, b) ((a) > (b) ? (a) : (b))
#endif
#ifndef static_assert
#define static_assert _Static_assert
#endif

#define CYW43_LWIP 0
#define CYW43_NETUTILS 0
#define CYW43_USE_SPI 1
#define CYW43_SPI_PIO 0
#define CYW43_ENABLE_BLUETOOTH 1
#define CYW43_GPIO 0
#define CYW43_USE_OTP_MAC 1
#define CYW43_USE_STATS 0

#define CYW43_HOST_NAME "Keel"

#define CYW43_DEFAULT_PIN_WL_REG_ON 23
#define CYW43_DEFAULT_PIN_WL_DATA_OUT 24
#define CYW43_DEFAULT_PIN_WL_DATA_IN 24
#define CYW43_DEFAULT_PIN_WL_HOST_WAKE 24
#define CYW43_DEFAULT_PIN_WL_CLOCK 29
#define CYW43_DEFAULT_PIN_WL_CS 25

#define CYW43_PIN_WL_REG_ON CYW43_DEFAULT_PIN_WL_REG_ON
#define CYW43_PIN_WL_DATA_OUT CYW43_DEFAULT_PIN_WL_DATA_OUT
#define CYW43_PIN_WL_DATA_IN CYW43_DEFAULT_PIN_WL_DATA_IN
#define CYW43_PIN_WL_HOST_WAKE CYW43_DEFAULT_PIN_WL_HOST_WAKE
#define CYW43_PIN_WL_CLOCK CYW43_DEFAULT_PIN_WL_CLOCK
#define CYW43_PIN_WL_CS CYW43_DEFAULT_PIN_WL_CS
#define CYW43_PIN_WL_IRQ CYW43_DEFAULT_PIN_WL_HOST_WAKE

#define CYW43_CHIPSET_FIRMWARE_INCLUDE_FILE "wb43439A0_7_95_49_00_combined.h"
#define CYW43_WIFI_NVRAM_INCLUDE_FILE "wifi_nvram_43439.h"

#define CYW43_EPERM (-1)
#define CYW43_EIO (-2)
#define CYW43_EINVAL (-3)
#define CYW43_ETIMEDOUT (-4)

#define CYW43_HAL_MAC_WLAN0 0

#define CYW43_PRINTF(...) ((void)0)
#define CYW43_DEBUG(...) ((void)0)
#define CYW43_INFO(...) ((void)0)
#define CYW43_WARN(...) ((void)0)
#define CYW43_VDEBUG(...) ((void)0)

#define CYW43_THREAD_ENTER
#define CYW43_THREAD_EXIT
#define CYW43_THREAD_LOCK_CHECK

#define cyw43_hal_pin_obj_t unsigned

#define CYW43_HAL_PIN_MODE_INPUT 0
#define CYW43_HAL_PIN_MODE_OUTPUT 1
#define CYW43_HAL_PIN_PULL_NONE 0
#define CYW43_HAL_PIN_PULL_UP 1
#define CYW43_HAL_PIN_PULL_DOWN 2

void cyw43_hal_pin_config(cyw43_hal_pin_obj_t pin, uint32_t mode, uint32_t pull, uint32_t alt);
int cyw43_hal_pin_read(cyw43_hal_pin_obj_t pin);
void cyw43_hal_pin_low(cyw43_hal_pin_obj_t pin);
void cyw43_hal_pin_high(cyw43_hal_pin_obj_t pin);
void cyw43_hal_pin_config_irq_falling(cyw43_hal_pin_obj_t pin, int enable);

void cyw43_hal_get_mac(int idx, uint8_t buf[6]);
void cyw43_hal_generate_laa_mac(int idx, uint8_t buf[6]);

uint32_t cyw43_hal_ticks_us(void);
uint32_t cyw43_hal_ticks_ms(void);
void cyw43_delay_ms(uint32_t ms);
void cyw43_delay_us(uint32_t us);
void cyw43_await_background_or_timeout_us(uint32_t timeout_us);
void cyw43_schedule_internal_poll_dispatch(void (*func)(void));
void cyw43_post_poll_hook(void);

#define CYW43_SDPCM_SEND_COMMON_WAIT cyw43_await_background_or_timeout_us(1000);
#define CYW43_DO_IOCTL_WAIT cyw43_await_background_or_timeout_us(1000);
#define CYW43_POST_POLL_HOOK cyw43_post_poll_hook();

#define CYW43_ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#define STATIC static

void keel_cyw43_on_ethernet(int itf, const uint8_t *buf, size_t len);

void *cyw43_malloc(size_t n);
void cyw43_free(void *p);
void panic(const char *msg);

#endif
