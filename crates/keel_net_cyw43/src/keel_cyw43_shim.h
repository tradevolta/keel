/* SPDX-License-Identifier: Apache-2.0 */
#ifndef KEEL_CYW43_SHIM_H
#define KEEL_CYW43_SHIM_H

#include <stddef.h>
#include <stdint.h>

#define KEEL_CYW43_OK 0
#define KEEL_CYW43_IO -1
#define KEEL_CYW43_BAD -2
#define KEEL_CYW43_NOT_OPEN -3
#define KEEL_CYW43_IN_USE -4

int keel_cyw43_open(void);
void keel_cyw43_close(void);
int keel_cyw43_join(const uint8_t *ssid, size_t ssid_len,
                    const uint8_t *key, size_t key_len, int auth);
int keel_cyw43_leave(void);
void keel_cyw43_service(void);
int keel_cyw43_is_up(void);
int keel_cyw43_join_failed(void);
void keel_cyw43_mac(uint8_t mac[6]);
int keel_cyw43_send(const uint8_t *frame, size_t len);
/* 0: no frame; >0: length copied into frame */
int keel_cyw43_recv(uint8_t *frame, size_t max_len);

#endif
