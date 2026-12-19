/* SPDX-License-Identifier: Apache-2.0 */
#include "keel_cyw43_shim.h"
#include "keel_cyw43_configport.h"
#include "cyw43.h"
#include "cyw43_country.h"
#include "cyw43_ll.h"

#include <string.h>

#define RX_DEPTH 8
#define FRAME_MAX 1518

static int g_open = 0;
static uint8_t g_rx[RX_DEPTH][FRAME_MAX];
static uint16_t g_rx_len[RX_DEPTH];
static unsigned g_rx_head = 0;
static unsigned g_rx_count = 0;

void keel_cyw43_on_ethernet(int itf, const uint8_t *buf, size_t len)
{
    unsigned slot;
    (void)itf;
    if (buf == NULL || len < 14 || len > FRAME_MAX) {
        return;
    }
    if (g_rx_count >= RX_DEPTH) {
        return; /* drop: TCP resends */
    }
    slot = (g_rx_head + g_rx_count) % RX_DEPTH;
    memcpy(g_rx[slot], buf, len);
    g_rx_len[slot] = (uint16_t)len;
    g_rx_count++;
}

int keel_cyw43_open(void)
{
    if (g_open) {
        return KEEL_CYW43_IN_USE;
    }
    g_rx_head = 0;
    g_rx_count = 0;
    cyw43_init(&cyw43_state);
    cyw43_wifi_set_up(&cyw43_state, CYW43_ITF_STA, true, CYW43_COUNTRY_WORLDWIDE);
    g_open = 1;
    return KEEL_CYW43_OK;
}

void keel_cyw43_close(void)
{
    if (!g_open) {
        return;
    }
    cyw43_wifi_leave(&cyw43_state, CYW43_ITF_STA);
    cyw43_deinit(&cyw43_state);
    g_open = 0;
    g_rx_count = 0;
}

int keel_cyw43_join(const uint8_t *ssid, size_t ssid_len,
                    const uint8_t *key, size_t key_len, int auth)
{
    uint32_t auth_type;
    if (!g_open) {
        return KEEL_CYW43_NOT_OPEN;
    }
    if (ssid == NULL || ssid_len == 0 || ssid_len > 32) {
        return KEEL_CYW43_BAD;
    }
    if (auth == 0) {
        auth_type = CYW43_AUTH_OPEN;
        key_len = 0;
        key = NULL;
    } else {
        auth_type = CYW43_AUTH_WPA2_AES_PSK;
        if (key == NULL || key_len < 8 || key_len > 64) {
            return KEEL_CYW43_BAD;
        }
    }
    if (cyw43_wifi_join(&cyw43_state, ssid_len, ssid, key_len, key,
                        auth_type, NULL, 0) != 0) {
        return KEEL_CYW43_IO;
    }
    return KEEL_CYW43_OK;
}

int keel_cyw43_leave(void)
{
    if (!g_open) {
        return KEEL_CYW43_NOT_OPEN;
    }
    return cyw43_wifi_leave(&cyw43_state, CYW43_ITF_STA) == 0
        ? KEEL_CYW43_OK : KEEL_CYW43_IO;
}

void keel_cyw43_service(void)
{
    if (g_open && cyw43_poll != NULL) {
        cyw43_poll();
    }
}

int keel_cyw43_is_up(void)
{
    int st;
    if (!g_open) {
        return 0;
    }
    st = cyw43_wifi_link_status(&cyw43_state, CYW43_ITF_STA);
    return st == CYW43_LINK_JOIN || st == CYW43_LINK_NOIP || st == CYW43_LINK_UP;
}

int keel_cyw43_join_failed(void)
{
    int st;
    if (!g_open) {
        return 0;
    }
    st = cyw43_wifi_link_status(&cyw43_state, CYW43_ITF_STA);
    return st < 0;
}

void keel_cyw43_mac(uint8_t mac[6])
{
    if (!g_open) {
        memset(mac, 0, 6);
        return;
    }
    cyw43_wifi_get_mac(&cyw43_state, CYW43_ITF_STA, mac);
}

int keel_cyw43_send(const uint8_t *frame, size_t len)
{
    if (!g_open) {
        return KEEL_CYW43_NOT_OPEN;
    }
    if (frame == NULL || len < 14 || len > FRAME_MAX) {
        return KEEL_CYW43_BAD;
    }
    if (!keel_cyw43_is_up()) {
        return KEEL_CYW43_IO;
    }
    if (cyw43_send_ethernet(&cyw43_state, CYW43_ITF_STA, len, frame) != 0) {
        return KEEL_CYW43_IO;
    }
    return KEEL_CYW43_OK;
}

int keel_cyw43_recv(uint8_t *frame, size_t max_len)
{
    unsigned slot;
    uint16_t n;
    if (frame == NULL || max_len < FRAME_MAX) {
        return 0;
    }
    keel_cyw43_service();
    if (g_rx_count == 0) {
        return 0;
    }
    slot = g_rx_head;
    n = g_rx_len[slot];
    memcpy(frame, g_rx[slot], n);
    g_rx_head = (g_rx_head + 1) % RX_DEPTH;
    g_rx_count--;
    return (int)n;
}
