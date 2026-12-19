/* SPDX-License-Identifier: Apache-2.0 */
/* PSA secure-element driver for Keel.Net.TLS. MCU-agnostic: signing
 * is delegated to keel_tls_se_sign(), implemented in Ada.
 */
#ifndef KEEL_TLS_SE_H
#define KEEL_TLS_SE_H

#include <stddef.h>
#include <stdint.h>

#include "mbedtls/pk.h"

/* Register the PSA SE driver. Must run before psa_crypto_init(). */
int keel_tls_se_register(void);

/* Bind session_slot to an opaque PSA key for ATECC/SE slot se_slot. */
int keel_tls_se_bind(int session_slot, int se_slot, mbedtls_pk_context *pk);

/* Drop the opaque key for this TLS session. Does not erase the element. */
void keel_tls_se_unbind(int session_slot);

/* Ada hook: 32-byte digest in, 64-byte R||S out. Returns 0 on success. */
int keel_tls_se_sign(unsigned slot,
                     const uint8_t *digest,
                     size_t digest_len,
                     uint8_t *signature,
                     size_t signature_len);

#endif /* KEEL_TLS_SE_H */
