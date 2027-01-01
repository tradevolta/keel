/* SPDX-License-Identifier: Apache-2.0 */
#ifndef KEEL_BLE_CYW43_SHIM_H
#define KEEL_BLE_CYW43_SHIM_H

#include <stddef.h>
#include <stdint.h>

#define KEEL_BLE_CYW43_OK 0
#define KEEL_BLE_CYW43_IO -1
#define KEEL_BLE_CYW43_BAD -2
#define KEEL_BLE_CYW43_NOT_OPEN -3
#define KEEL_BLE_CYW43_IN_USE -4

int keel_ble_cyw43_open(void);
void keel_ble_cyw43_close(void);
void keel_ble_cyw43_service(void);
/* Copy one H4 packet (type + payload) into buf. 0: none; >0: length */
int keel_ble_cyw43_hci_read(uint8_t *buf, size_t max_len);
int keel_ble_cyw43_hci_write(const uint8_t *buf, size_t len);

#endif
