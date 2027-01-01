/* SPDX-License-Identifier: Apache-2.0 */
#include "keel_ble_cyw43_shim.h"
#include "keel_ble_cyw43_configport.h"
#include "cyw43.h"
#include "cyw43_country.h"

#include <string.h>

#define HCI_MAX 260

static int g_open = 0;
static uint8_t g_rx[4 + HCI_MAX] __attribute__((aligned(4)));
static uint8_t g_tx[4 + HCI_MAX] __attribute__((aligned(4)));
static uint8_t g_h4[HCI_MAX];
static uint32_t g_h4_len = 0;
static int g_h4_ready = 0;

void keel_cyw43_on_ethernet(int itf, const uint8_t *buf, size_t len)
{
    (void)itf;
    (void)buf;
    (void)len;
}

void cyw43_bluetooth_hci_process(void)
{
    /* Polled from Ada Service via cyw43_poll; nothing to do here. */
}

int keel_ble_cyw43_open(void)
{
    int ret;
    if (g_open) {
        return KEEL_BLE_CYW43_IN_USE;
    }
    g_h4_ready = 0;
    g_h4_len = 0;
    cyw43_init(&cyw43_state);
    /* Bring the chip up (loads the Wi-Fi+BT firmware) without joining */
    cyw43_wifi_set_up(&cyw43_state, CYW43_ITF_STA, true,
                      CYW43_COUNTRY_WORLDWIDE);
    ret = cyw43_bluetooth_hci_init();
    if (ret != 0) {
        cyw43_deinit(&cyw43_state);
        return KEEL_BLE_CYW43_IO;
    }
    g_open = 1;
    return KEEL_BLE_CYW43_OK;
}

void keel_ble_cyw43_close(void)
{
    if (!g_open) {
        return;
    }
    cyw43_deinit(&cyw43_state);
    g_open = 0;
    g_h4_ready = 0;
}

void keel_ble_cyw43_service(void)
{
    uint32_t len = 0;
    if (!g_open) {
        return;
    }
    if (cyw43_poll != NULL) {
        cyw43_poll();
    }
    if (g_h4_ready) {
        return;
    }
    if (cyw43_bluetooth_hci_read(g_rx, sizeof(g_rx), &len) != 0) {
        return;
    }
    if (len < 5) {
        return;
    }
    /* Bus header: 3 length octets + packet type at [3], payload at [4] */
    g_h4[0] = g_rx[3];
    if (len - 4 > HCI_MAX - 1) {
        return;
    }
    memcpy(g_h4 + 1, g_rx + 4, len - 4);
    g_h4_len = (len - 4) + 1;
    g_h4_ready = 1;
}

int keel_ble_cyw43_hci_read(uint8_t *buf, size_t max_len)
{
    if (!g_open || buf == NULL) {
        return 0;
    }
    keel_ble_cyw43_service();
    if (!g_h4_ready) {
        return 0;
    }
    if (g_h4_len > max_len) {
        g_h4_ready = 0;
        return 0;
    }
    memcpy(buf, g_h4, g_h4_len);
    g_h4_ready = 0;
    return (int)g_h4_len;
}

int keel_ble_cyw43_hci_write(const uint8_t *buf, size_t len)
{
    if (!g_open) {
        return KEEL_BLE_CYW43_NOT_OPEN;
    }
    if (buf == NULL || len < 2 || len > HCI_MAX) {
        return KEEL_BLE_CYW43_BAD;
    }
    /* cyw43_bluetooth_hci_write wants 4 header octets; type in [3] */
    memset(g_tx, 0, 4);
    g_tx[3] = buf[0];
    memcpy(g_tx + 4, buf + 1, len - 1);
    if (cyw43_bluetooth_hci_write(g_tx, (uint32_t)(len + 3)) != 0) {
        return KEEL_BLE_CYW43_IO;
    }
    return KEEL_BLE_CYW43_OK;
}
