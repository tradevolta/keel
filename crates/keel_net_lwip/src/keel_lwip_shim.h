/* SPDX-License-Identifier: Apache-2.0 */
/* Portable C99 shim between Ada Keel.Net.LWIP and lwIP 2.2.1 (NO_SYS,
 * raw API, static pools). Zero OS/POSIX/heap dependencies.
 *
 * The Ethernet link is reached through two callbacks supplied by Ada
 * (Keel.Net.Link): tx_fn sends one frame, rx_fn returns the next
 * received frame (0 if none) or < 0 on a link error.
 */
#ifndef KEEL_LWIP_SHIM_H
#define KEEL_LWIP_SHIM_H

#include <stddef.h>
#include <stdint.h>

#define KEEL_LWIP_SLOTS 8

/* Return codes */
#define KEEL_LWIP_OK          0
#define KEEL_LWIP_WOULD_BLOCK -1
#define KEEL_LWIP_NO_SLOT     -2
#define KEEL_LWIP_BAD_ARG     -3
#define KEEL_LWIP_NOT_OPEN    -4
#define KEEL_LWIP_NO_MEM      -5
#define KEEL_LWIP_IO_ERR      -6
#define KEEL_LWIP_IN_USE      -7

/* Slot kinds */
#define KEEL_LWIP_TCP 0
#define KEEL_LWIP_UDP 1

/* Slot states, same order as Keel.Net.Backend.Socket_State */
#define KEEL_LWIP_ST_CLOSED     0
#define KEEL_LWIP_ST_OPENING    1
#define KEEL_LWIP_ST_LISTENING  2
#define KEEL_LWIP_ST_CONNECTING 3
#define KEEL_LWIP_ST_CONNECTED  4
#define KEEL_LWIP_ST_CLOSING    5
#define KEEL_LWIP_ST_FAILED     6

/* Failure reasons (Net_Status values by position) */
#define KEEL_LWIP_R_OK       0
#define KEEL_LWIP_R_TIMEOUT  8
#define KEEL_LWIP_R_REFUSED  10
#define KEEL_LWIP_R_RESET    12
#define KEEL_LWIP_R_UNREACH  13

typedef int (*keel_lwip_tx_fn)(void *ctx, const uint8_t *frame, uint16_t len);
typedef int (*keel_lwip_rx_fn)(void *ctx, uint8_t *frame, uint16_t max_len);

/* Start the stack on one Ethernet link. dhcp != 0 starts the DHCP
 * client (ip/mask/gw ignored); otherwise the static address is set.
 * Addresses are 4 bytes, most significant first. */
int keel_lwip_open(const uint8_t mac[6], int dhcp,
                   const uint8_t ip[4], const uint8_t mask[4],
                   const uint8_t gw[4],
                   keel_lwip_tx_fn tx_fn, keel_lwip_rx_fn rx_fn, void *ctx);

/* Abort every pcb and take the interface down. */
void keel_lwip_close(void);

/* One poll: link state, received frames into lwIP, lwIP timers.
 * now_ms is a monotonic millisecond count. */
int keel_lwip_poll(uint32_t now_ms, int link_up);

/* 0 down, 1 link up without an address, 2 address ready. */
int keel_lwip_link_state(void);
void keel_lwip_address(uint8_t ip[4]);

int keel_lwip_slot_acquire(int kind);
void keel_lwip_slot_release(int slot);
int keel_lwip_tcp_connect(int slot, const uint8_t ip[4], uint16_t port);
int keel_lwip_tcp_listen(int slot, uint16_t port);
int keel_lwip_udp_bind(int slot, uint16_t port);
int keel_lwip_slot_close(int slot);

void keel_lwip_slot_state(int slot, int *state, int *reason);

int keel_lwip_tcp_pull(int slot, uint8_t *buf, uint16_t len, uint16_t *got);
int keel_lwip_tcp_push(int slot, const uint8_t *buf, uint16_t len, uint16_t *sent);

uint16_t keel_lwip_udp_pending(int slot);
int keel_lwip_udp_pull(int slot, uint8_t *buf, uint16_t len, uint16_t *got,
                       uint8_t from[4], uint16_t *port);
int keel_lwip_udp_push(int slot, const uint8_t *buf, uint16_t len,
                       const uint8_t to[4], uint16_t port);

/* Test/diagnostic counters */
uint32_t keel_lwip_asserts(void);
void keel_lwip_seed(uint32_t seed);

#endif /* KEEL_LWIP_SHIM_H */
