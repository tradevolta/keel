/* SPDX-License-Identifier: Apache-2.0 */
/* RP2350 HAL and half-duplex gSPI for the CYW43439 on the Pico 2 W.
 * Pins (Pico 2 W datasheet): WL_ON GP23, DATA/IRQ GP24, CS GP25,
 * CLK GP29. Bit-banged through SIO so the DATA pin can change
 * direction; Keel.GPIO pins are input or output, not both.
 */
#include "keel_ble_cyw43_configport.h"
#include "cyw43.h"
#include "cyw43_internal.h"
#include "cyw43_spi.h"

#include <string.h>

#define SIO_BASE        0xD0000000u
#define IO_BANK0_BASE   0x40028000u
#define PADS_BANK0_BASE 0x40038000u
#define RESETS_BASE     0x40020000u

#define SIO_GPIO_IN     (*(volatile uint32_t *)(SIO_BASE + 0x004))
#define SIO_GPIO_OUT_SET (*(volatile uint32_t *)(SIO_BASE + 0x018))
#define SIO_GPIO_OUT_CLR (*(volatile uint32_t *)(SIO_BASE + 0x01C))
#define SIO_GPIO_OE_SET (*(volatile uint32_t *)(SIO_BASE + 0x028))
#define SIO_GPIO_OE_CLR (*(volatile uint32_t *)(SIO_BASE + 0x02C))

#define RESETS_RESET    (*(volatile uint32_t *)(RESETS_BASE + 0x0))
#define RESETS_DONE     (*(volatile uint32_t *)(RESETS_BASE + 0x8))
#define RESETS_IO_BANK0 (1u << 6)
#define RESETS_PADS     (1u << 9)

static uint32_t g_spi_polarity = 0;
static uint8_t g_mac[6];
static int g_mac_set = 0;

extern uint32_t keel_cyw43_ticks_us(void);
extern uint32_t keel_cyw43_board_id(void);

static void delay_cycles(uint32_t n)
{
    while (n-- > 0) {
        __asm__ volatile ("nop");
    }
}

static void gpio_func_sio(unsigned pin)
{
    volatile uint32_t *ctrl =
        (volatile uint32_t *)(IO_BANK0_BASE + 0x004 + pin * 8);
    volatile uint32_t *pad =
        (volatile uint32_t *)(PADS_BANK0_BASE + 0x004 + pin * 4);
    /* FUNCSEL 5 = SIO; pad: IE on, OD off, 4 mA */
    *ctrl = 5;
    *pad = (1u << 6) | (1u << 4); /* IE | DRIVE 4mA, OD=0 */
}

static void gpio_pull(unsigned pin, uint32_t pull)
{
    volatile uint32_t *pad =
        (volatile uint32_t *)(PADS_BANK0_BASE + 0x004 + pin * 4);
    uint32_t v = *pad;
    v &= ~((1u << 2) | (1u << 3));
    if (pull == CYW43_HAL_PIN_PULL_UP) {
        v |= (1u << 3);
    } else if (pull == CYW43_HAL_PIN_PULL_DOWN) {
        v |= (1u << 2);
    }
    *pad = v;
}

static void gpio_out(unsigned pin, int high)
{
    uint32_t bit = 1u << pin;
    SIO_GPIO_OE_SET = bit;
    if (high) {
        SIO_GPIO_OUT_SET = bit;
    } else {
        SIO_GPIO_OUT_CLR = bit;
    }
}

static void gpio_in(unsigned pin)
{
    SIO_GPIO_OE_CLR = 1u << pin;
}

static int gpio_get(unsigned pin)
{
    return (SIO_GPIO_IN >> pin) & 1u;
}

static void bus_init_pins(void)
{
    RESETS_RESET &= ~(RESETS_IO_BANK0 | RESETS_PADS);
    while ((RESETS_DONE & (RESETS_IO_BANK0 | RESETS_PADS))
           != (RESETS_IO_BANK0 | RESETS_PADS)) {
    }
    gpio_func_sio(CYW43_PIN_WL_REG_ON);
    gpio_func_sio(CYW43_PIN_WL_DATA_OUT);
    gpio_func_sio(CYW43_PIN_WL_CLOCK);
    gpio_func_sio(CYW43_PIN_WL_CS);
    gpio_out(CYW43_PIN_WL_CS, 1);
    gpio_out(CYW43_PIN_WL_CLOCK, 0);
    gpio_out(CYW43_PIN_WL_DATA_OUT, 0);
}

void cyw43_hal_pin_config(cyw43_hal_pin_obj_t pin, uint32_t mode, uint32_t pull, uint32_t alt)
{
    (void)alt;
    gpio_func_sio(pin);
    gpio_pull(pin, pull);
    if (mode == CYW43_HAL_PIN_MODE_OUTPUT) {
        gpio_out(pin, 0);
    } else {
        gpio_in(pin);
    }
}

int cyw43_hal_pin_read(cyw43_hal_pin_obj_t pin)
{
    return gpio_get(pin);
}

void cyw43_hal_pin_low(cyw43_hal_pin_obj_t pin)
{
    gpio_out(pin, 0);
}

void cyw43_hal_pin_high(cyw43_hal_pin_obj_t pin)
{
    gpio_out(pin, 1);
}

void cyw43_hal_pin_config_irq_falling(cyw43_hal_pin_obj_t pin, int enable)
{
    (void)pin;
    (void)enable;
    /* Polled: Service reads the IRQ/HOST_WAKE pin. */
}

void cyw43_hal_get_mac(int idx, uint8_t buf[6])
{
    (void)idx;
    if (g_mac_set) {
        memcpy(buf, g_mac, 6);
    } else {
        cyw43_hal_generate_laa_mac(idx, buf);
    }
}

void cyw43_hal_generate_laa_mac(int idx, uint8_t buf[6])
{
    uint32_t id = keel_cyw43_board_id();
    (void)idx;
    buf[0] = 0x02;
    buf[1] = 0x4B;
    buf[2] = 0x45;
    buf[3] = (uint8_t)(id >> 16);
    buf[4] = (uint8_t)(id >> 8);
    buf[5] = (uint8_t)id;
    memcpy(g_mac, buf, 6);
    g_mac_set = 1;
}

uint32_t cyw43_hal_ticks_us(void)
{
    return keel_cyw43_ticks_us();
}

uint32_t cyw43_hal_ticks_ms(void)
{
    return keel_cyw43_ticks_us() / 1000u;
}

void cyw43_delay_us(uint32_t us)
{
    uint32_t start = cyw43_hal_ticks_us();
    while ((cyw43_hal_ticks_us() - start) < us) {
    }
}

void cyw43_delay_ms(uint32_t ms)
{
    cyw43_delay_us(ms * 1000u);
}

void cyw43_await_background_or_timeout_us(uint32_t timeout_us)
{
    if (cyw43_poll != NULL) {
        cyw43_poll();
    }
    cyw43_delay_us(timeout_us > 50u ? 50u : timeout_us);
}

void cyw43_schedule_internal_poll_dispatch(void (*func)(void))
{
    if (func != NULL) {
        func();
    }
}

void cyw43_post_poll_hook(void)
{
}

void cyw43_cb_tcpip_init(cyw43_t *self, int itf)
{
    (void)self;
    (void)itf;
}

void cyw43_cb_tcpip_deinit(cyw43_t *self, int itf)
{
    (void)self;
    (void)itf;
}

void cyw43_cb_tcpip_set_link_up(cyw43_t *self, int itf)
{
    (void)self;
    (void)itf;
}

void cyw43_cb_tcpip_set_link_down(cyw43_t *self, int itf)
{
    (void)self;
    (void)itf;
}

int cyw43_tcpip_link_status(cyw43_t *self, int itf)
{
    return cyw43_wifi_link_status(self, itf);
}

void cyw43_cb_process_ethernet(void *cb_data, int itf, size_t len, const uint8_t *buf)
{
    (void)cb_data;
    keel_cyw43_on_ethernet(itf, buf, len);
}

/* ---- half-duplex gSPI ---- */

static void spi_clock_bit_out(int bit)
{
    gpio_out(CYW43_PIN_WL_DATA_OUT, bit);
    delay_cycles(4);
    gpio_out(CYW43_PIN_WL_CLOCK, g_spi_polarity ? 0 : 1);
    delay_cycles(4);
    gpio_out(CYW43_PIN_WL_CLOCK, g_spi_polarity ? 1 : 0);
}

static int spi_clock_bit_in(void)
{
    int bit;
    gpio_in(CYW43_PIN_WL_DATA_IN);
    delay_cycles(4);
    gpio_out(CYW43_PIN_WL_CLOCK, g_spi_polarity ? 0 : 1);
    delay_cycles(4);
    bit = gpio_get(CYW43_PIN_WL_DATA_IN);
    gpio_out(CYW43_PIN_WL_CLOCK, g_spi_polarity ? 1 : 0);
    return bit;
}

static void spi_write_bytes(const uint8_t *tx, size_t n)
{
    size_t i;
    int b;
    gpio_func_sio(CYW43_PIN_WL_DATA_OUT);
    for (i = 0; i < n; i++) {
        for (b = 7; b >= 0; b--) {
            spi_clock_bit_out((tx[i] >> b) & 1);
        }
    }
}

static void spi_read_bytes(uint8_t *rx, size_t n)
{
    size_t i;
    int b;
    gpio_in(CYW43_PIN_WL_DATA_IN);
    gpio_pull(CYW43_PIN_WL_DATA_IN, CYW43_HAL_PIN_PULL_DOWN);
    for (i = 0; i < n; i++) {
        uint8_t v = 0;
        for (b = 7; b >= 0; b--) {
            v = (uint8_t)((v << 1) | spi_clock_bit_in());
        }
        rx[i] = v;
    }
}

int cyw43_spi_init(cyw43_int_t *self)
{
    (void)self;
    bus_init_pins();
    g_spi_polarity = 1; /* chip boots with CPOL=1 until bus control is written */
    return 0;
}

void cyw43_spi_deinit(cyw43_int_t *self)
{
    (void)self;
}

void cyw43_spi_gpio_setup(void)
{
    bus_init_pins();
}

void cyw43_spi_reset(void)
{
    gpio_out(CYW43_PIN_WL_REG_ON, 0);
    cyw43_delay_ms(20);
    gpio_out(CYW43_PIN_WL_REG_ON, 1);
    cyw43_delay_ms(250);
    gpio_in(CYW43_PIN_WL_HOST_WAKE);
}

void cyw43_spi_set_polarity(cyw43_int_t *self, int pol)
{
    (void)self;
    g_spi_polarity = pol ? 1 : 0;
    gpio_out(CYW43_PIN_WL_CLOCK, g_spi_polarity ? 1 : 0);
}

int cyw43_spi_transfer(cyw43_int_t *self, const uint8_t *tx, size_t tx_length,
                       uint8_t *rx, size_t rx_length)
{
    (void)self;
    if (tx == NULL && rx == NULL) {
        return -CYW43_EINVAL;
    }
    gpio_out(CYW43_PIN_WL_CS, 0);
    delay_cycles(8);
    if (rx == NULL) {
        if (tx == NULL || tx_length == 0) {
            gpio_out(CYW43_PIN_WL_CS, 1);
            return -CYW43_EINVAL;
        }
        spi_write_bytes(tx, tx_length);
    } else {
        /* Write the 4-byte command, then read the rest into rx+4.
         * Matches cyw43_spi.c: transfer(buf, n, buf, n), result at +4
         * for an 8-byte register read; payload of a block read lands
         * at spid_buf because the command sits 4 bytes before it.
         */
        const uint8_t *cmd = tx != NULL ? tx : rx;
        size_t cmd_len = 4;
        if (tx_length < 4 || rx_length < 4) {
            gpio_out(CYW43_PIN_WL_CS, 1);
            return -CYW43_EINVAL;
        }
        spi_write_bytes(cmd, cmd_len);
        spi_read_bytes(rx + 4, rx_length - 4);
        memset(rx, 0, 4);
    }
    delay_cycles(8);
    gpio_out(CYW43_PIN_WL_CS, 1);
    delay_cycles(8);
    return 0;
}

/* Static stand-ins for the pico-sdk BT download path. Two slots
 * cover cybt_fw_download_prepare's write and hex buffers.
 */
#define MALLOC_SLOTS 2
#define MALLOC_BYTES 512
static uint8_t g_malloc_mem[MALLOC_SLOTS][MALLOC_BYTES]
    __attribute__((aligned(4)));
static int g_malloc_used[MALLOC_SLOTS];

void *cyw43_malloc(size_t n)
{
    int i;
    if (n == 0 || n > MALLOC_BYTES) {
        return NULL;
    }
    for (i = 0; i < MALLOC_SLOTS; i++) {
        if (!g_malloc_used[i]) {
            g_malloc_used[i] = 1;
            return g_malloc_mem[i];
        }
    }
    return NULL;
}

void cyw43_free(void *p)
{
    int i;
    if (p == NULL) {
        return;
    }
    for (i = 0; i < MALLOC_SLOTS; i++) {
        if (p == (void *)g_malloc_mem[i]) {
            g_malloc_used[i] = 0;
            return;
        }
    }
}

void panic(const char *msg)
{
    (void)msg;
    for (;;) {
    }
}
