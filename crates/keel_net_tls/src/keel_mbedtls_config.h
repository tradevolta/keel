/* SPDX-License-Identifier: Apache-2.0 */
/* Portable mbedTLS 3.6 LTS configuration for Keel.Net.TLS.
 * - Zero C heap: uses MBEDTLS_MEMORY_BUFFER_ALLOC_C over a static pool.
 * - Zero OS/POSIX dependencies: no BSD sockets, no filesystem, no
 *   platform entropy, no libc time/gmtime_r.
 * - Portable C99 across host (x86_64/arm64) and MCUs (ARM Cortex-M,
 *   RISC-V ESP32-P4, Xtensa ESP32-S3).
 */
#ifndef KEEL_MBEDTLS_CONFIG_H
#define KEEL_MBEDTLS_CONFIG_H

/* Platform & static buffer allocator (no malloc/calloc/free) */
#define MBEDTLS_PLATFORM_C
#define MBEDTLS_PLATFORM_FPRINTF_MACRO keel_tls_fprintf
int keel_tls_fprintf(void *stream, const char *fmt, ...);
#define MBEDTLS_PLATFORM_MEMORY
#define MBEDTLS_MEMORY_BUFFER_ALLOC_C
#if !defined(__arm__) && !defined(__riscv) && !defined(__XTENSA__)
#define MBEDTLS_MEMORY_DEBUG
#endif

/* Pluggable wall-clock time for X.509 validity checks (no libc time()) */
#define MBEDTLS_HAVE_TIME
#define MBEDTLS_HAVE_TIME_DATE
#define MBEDTLS_PLATFORM_TIME_ALT
#define MBEDTLS_PLATFORM_GMTIME_R_ALT
#define MBEDTLS_PLATFORM_MS_TIME_ALT

/* Pluggable entropy only (no /dev/urandom or OS calls) */
#define MBEDTLS_NO_PLATFORM_ENTROPY
#define MBEDTLS_ENTROPY_HARDWARE_ALT
#define MBEDTLS_ENTROPY_C
#define MBEDTLS_CTR_DRBG_C

/* PSA Crypto core (required by TLS 1.3 and ATECC608B secure-element seam) */
#define MBEDTLS_PSA_CRYPTO_C
#define MBEDTLS_PSA_CRYPTO_CLIENT
/* Opaque PSA keys: TLS client auth signs through a registered SE driver.
 * STORAGE_C is required by the SE driver; ITS is a static RAM table
 * (no filesystem) so the crate stays MCU-agnostic.
 */
#define MBEDTLS_USE_PSA_CRYPTO
#define MBEDTLS_PSA_CRYPTO_STORAGE_C
#define MBEDTLS_PSA_CRYPTO_SE_C

/* TLS 1.2 + TLS 1.3 client */
#define MBEDTLS_SSL_TLS_C
#define MBEDTLS_SSL_CLI_C
#define MBEDTLS_SSL_PROTO_TLS1_2
#define MBEDTLS_SSL_PROTO_TLS1_3
#define MBEDTLS_SSL_TLS1_3_COMPATIBILITY_MODE
#define MBEDTLS_SSL_TLS1_3_KEY_EXCHANGE_MODE_EPHEMERAL_ENABLED
#define MBEDTLS_SSL_SERVER_NAME_INDICATION
#define MBEDTLS_SSL_ALPN
#define MBEDTLS_SSL_KEEP_PEER_CERTIFICATE

/* Key exchanges */
#define MBEDTLS_KEY_EXCHANGE_ECDHE_ECDSA_ENABLED
#define MBEDTLS_KEY_EXCHANGE_ECDHE_RSA_ENABLED

/* Symmetric ciphers (RFC 7925 + modern AEAD) */
#define MBEDTLS_CIPHER_C
#define MBEDTLS_AES_C
#define MBEDTLS_AES_ROM_TABLES
#define MBEDTLS_GCM_C
#define MBEDTLS_CCM_C
#define MBEDTLS_CHACHA20_C
#define MBEDTLS_POLY1305_C
#define MBEDTLS_CHACHAPOLY_C

/* Hashes & KDF */
#define MBEDTLS_MD_C
#define MBEDTLS_SHA224_C
#define MBEDTLS_SHA256_C
#define MBEDTLS_SHA384_C
#define MBEDTLS_SHA512_C
#define MBEDTLS_HKDF_C

/* Asymmetric crypto: ECC (P-256, P-384, X25519) + RSA */
#define MBEDTLS_BIGNUM_C
#define MBEDTLS_ECP_C
#define MBEDTLS_ECP_NIST_OPTIM
#define MBEDTLS_ECP_DP_SECP256R1_ENABLED
#define MBEDTLS_ECP_DP_SECP384R1_ENABLED
#define MBEDTLS_ECP_DP_CURVE25519_ENABLED
#define MBEDTLS_ECDH_C
#define MBEDTLS_ECDSA_C
#define MBEDTLS_RSA_C
#define MBEDTLS_PKCS1_V15
#define MBEDTLS_PKCS1_V21

/* X.509 & PEM/DER parsing */
#define MBEDTLS_ASN1_PARSE_C
#define MBEDTLS_ASN1_WRITE_C
#define MBEDTLS_BASE64_C
#define MBEDTLS_OID_C
#define MBEDTLS_PEM_PARSE_C
#define MBEDTLS_PK_C
#define MBEDTLS_PK_PARSE_C
#define MBEDTLS_X509_USE_C
#define MBEDTLS_X509_CRT_PARSE_C
#define MBEDTLS_X509_REMOVE_INFO

/* Record sizing: 16 KB RX for full TLS compatibility, 4 KB TX for RAM */
#define MBEDTLS_SSL_IN_CONTENT_LEN   16384
#define MBEDTLS_SSL_OUT_CONTENT_LEN   4096

/* Lean footprint */
#define MBEDTLS_SSL_MAX_FRAGMENT_LENGTH

#endif /* KEEL_MBEDTLS_CONFIG_H */
