/* SPDX-License-Identifier: Apache-2.0 */
/* Portable C99 shim between Ada Keel.Net.TLS and mbedTLS 3.6 LTS. */
#ifndef KEEL_TLS_SHIM_H
#define KEEL_TLS_SHIM_H

#include <stddef.h>
#include <stdint.h>

#define KEEL_TLS_MAX_SESSIONS 4

/* Shim return codes (0 = OK, negative = error or non-blocking retry) */
#define KEEL_TLS_OK           0
#define KEEL_TLS_WANT_READ   -1
#define KEEL_TLS_WANT_WRITE  -2
#define KEEL_TLS_EOF         -3
#define KEEL_TLS_NO_SLOT     -4
#define KEEL_TLS_BAD_ARG     -5
#define KEEL_TLS_NOT_OPEN    -6
#define KEEL_TLS_BAD_CERT    -7
#define KEEL_TLS_VERIFY_FAIL -8
#define KEEL_TLS_HANDSHAKE   -9
#define KEEL_TLS_NO_MEM      -10
#define KEEL_TLS_IO_ERR      -11
#define KEEL_TLS_CONN_RESET  -12
#define KEEL_TLS_NO_POOL     -13

/* Verify modes matching Keel.Net.TLS_State.Verify_Mode */
#define KEEL_TLS_VERIFY_NONE     0
#define KEEL_TLS_VERIFY_OPTIONAL 1
#define KEEL_TLS_VERIFY_REQUIRED 2

/* Non-blocking BIO callbacks implemented in Ada over Keel.Net.Stream.
 * Must return:
 *   > 0  : bytes transferred
 *     0  : EOF (for recv)
 *    -1  : Would_Block (WANT_READ / WANT_WRITE)
 *    -2  : Connection_Reset
 *    -3  : other IO error
 */
typedef int (*keel_tls_send_fn)(void *ctx, const uint8_t *buf, size_t len);
typedef int (*keel_tls_recv_fn)(void *ctx, uint8_t *buf, size_t len);

/* Pluggable entropy source implemented in Ada (e.g. MCU TRNG or host RNG).
 * Must return 0 on success, non-zero on failure.
 */
typedef int (*keel_tls_entropy_fn)(void *ctx, uint8_t *out, size_t len);

/* Optional wall-clock callback returning Unix epoch seconds (> 0).
 * Returning 0 disables X.509 time comparison for this session.
 */
typedef int64_t (*keel_tls_clock_fn)(void *ctx);

/* Initialize the static mbedTLS buffer pool. May be called once before
 * opening sessions; if not called, keel_tls_open initializes an internal
 * default static pool.
 */
int keel_tls_pool_init(uint8_t *pool_buf, size_t pool_len);

/* Query current and peak bytes used in the static mbedTLS buffer pool. */
void keel_tls_pool_usage(size_t *cur_used, size_t *max_used);

/* Open a TLS client session into a static slot (0 .. KEEL_TLS_MAX_SESSIONS-1).
 * Returns KEEL_TLS_OK and writes *out_slot on success.
 */
int keel_tls_open(
    int *out_slot,
    keel_tls_send_fn send_fn,
    keel_tls_recv_fn recv_fn,
    void *bio_ctx,
    keel_tls_entropy_fn entropy_fn,
    void *entropy_ctx,
    keel_tls_clock_fn clock_fn,
    void *clock_ctx,
    const char *hostname,
    size_t hostname_len,
    const uint8_t *ca_cert,
    size_t ca_cert_len,
    const uint8_t *client_cert,
    size_t client_cert_len,
    const uint8_t *client_key,
    size_t client_key_len,
    int verify_mode,
    int use_secure_element,
    int secure_slot,
    int *out_mbedtls_err);

/* Drive the non-blocking TLS handshake one step. */
int keel_tls_handshake(int slot, uint32_t *out_verify_flags, int *out_mbedtls_err);

/* Non-blocking decrypted read. */
int keel_tls_read(int slot, uint8_t *buf, size_t len, size_t *out_got, int *out_mbedtls_err);

/* Non-blocking encrypted write. */
int keel_tls_write(int slot, const uint8_t *buf, size_t len, size_t *out_sent, int *out_mbedtls_err);

/* Bytes already decrypted and buffered inside mbedTLS. */
size_t keel_tls_avail(int slot);

/* Send best-effort close_notify and release the session slot. */
void keel_tls_close(int slot);

#endif /* KEEL_TLS_SHIM_H */
