/* SPDX-License-Identifier: Apache-2.0 */
/* Portable C99 shim between Ada Keel.Net.TLS and mbedTLS 3.6 LTS.
 * Zero C heap allocations; zero OS/POSIX/MCU headers.
 */
#include "keel_tls_shim.h"

#include <string.h>

#include "mbedtls/ctr_drbg.h"
#include "mbedtls/entropy.h"
#include "mbedtls/error.h"
#include "mbedtls/memory_buffer_alloc.h"
#include "mbedtls/platform.h"
#include "mbedtls/platform_time.h"

#include "mbedtls/pk.h"
#include "mbedtls/ssl.h"
#include "mbedtls/ssl_ciphersuites.h"
#include "mbedtls/x509_crt.h"
#include "psa/crypto.h"

#include "keel_tls_se.h"

/* Default static pool (96 KB) used if caller does not supply one via
 * keel_tls_pool_init(). Sized to support concurrent TLS 1.2/1.3 sessions
 * with RSA/ECDSA certificates without touching the C heap.
 */
#define KEEL_TLS_DEFAULT_POOL_SIZE (96U * 1024U)
static uint8_t g_default_pool[KEEL_TLS_DEFAULT_POOL_SIZE];
static int g_pool_ready = 0;
static int g_psa_ready = 0;

/* Active clock callback for mbedtls_time_alt (single-threaded polled model) */
static keel_tls_clock_fn g_active_clock_fn = NULL;
static void *g_active_clock_ctx = NULL;

/* Active entropy callback for PSA/DRBG */
static keel_tls_entropy_fn g_active_entropy_fn = NULL;
static void *g_active_entropy_ctx = NULL;

/* Portable mbedtls_time() via pluggable clock callback */
static mbedtls_time_t keel_mbedtls_time(mbedtls_time_t *timer) {
    mbedtls_time_t now = 0;
    if (g_active_clock_fn != NULL) {
        int64_t t = g_active_clock_fn(g_active_clock_ctx);
        if (t > 0) {
            now = (mbedtls_time_t)t;
        }
    }
    if (timer != NULL) {
        *timer = now;
    }
    return now;
}

/* Portable millisecond clock for TLS 1.3 ticket age. Uses the
 * session wall-clock when one is set; otherwise 0.
 */
mbedtls_ms_time_t mbedtls_ms_time(void)
{
    mbedtls_time_t now = keel_mbedtls_time(NULL);
    if (now <= 0) {
        return 0;
    }
    return (mbedtls_ms_time_t)now * 1000;
}

/* Pure C99 civil-from-days UTC breakdown (Howard Hinnant's algorithm).
 * Avoids any dependency on libc gmtime_r() or TZ databases.
 */
struct tm *mbedtls_platform_gmtime_r(const mbedtls_time_t *tt, struct tm *tm_buf) {
    int64_t secs;
    int64_t days;
    int64_t rem;
    int64_t z;
    int64_t era;
    uint64_t doe;
    uint64_t yoe;
    int64_t y;
    uint64_t doy;
    uint64_t mp;
    uint64_t d;
    uint64_t m;

    if (tt == NULL || tm_buf == NULL) {
        return NULL;
    }

    secs = (int64_t)(*tt);
    days = secs / 86400;
    rem  = secs % 86400;
    if (rem < 0) {
        rem += 86400;
        days -= 1;
    }

    z   = days + 719468;
    era = (z >= 0 ? z : z - 146096) / 146097;
    doe = (uint64_t)(z - era * 146097);
    yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    y   = (int64_t)yoe + era * 400;
    doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    mp  = (5 * doy + 2) / 153;
    d   = doy - (153 * mp + 2) / 5 + 1;
    m   = mp + (mp < 10 ? 3 : (uint64_t)(-9));
    y  += (m <= 2) ? 1 : 0;

    memset(tm_buf, 0, sizeof(*tm_buf));
    tm_buf->tm_sec  = (int)(rem % 60);
    tm_buf->tm_min  = (int)((rem / 60) % 60);
    tm_buf->tm_hour = (int)(rem / 3600);
    tm_buf->tm_mday = (int)d;
    tm_buf->tm_mon  = (int)(m - 1);
    tm_buf->tm_year = (int)(y - 1900);
    tm_buf->tm_yday = (int)doy;
    tm_buf->tm_wday = (int)((days >= -4 ? (days + 4) % 7 : (days + 5) % 7 + 6));
    tm_buf->tm_isdst = 0;

    return tm_buf;
}

typedef struct {
    int in_use;
    keel_tls_send_fn send_fn;
    keel_tls_recv_fn recv_fn;
    void *bio_ctx;
    keel_tls_entropy_fn entropy_fn;
    void *entropy_ctx;
    keel_tls_clock_fn clock_fn;
    void *clock_ctx;
    int has_client_cred;
    int use_secure_element;
    mbedtls_ssl_context ssl;
    mbedtls_ssl_config conf;
    mbedtls_x509_crt cacert;
    mbedtls_x509_crt clicert;
    mbedtls_pk_context pkey;
    mbedtls_entropy_context entropy;
    mbedtls_ctr_drbg_context ctr_drbg;
} keel_tls_session_t;

static keel_tls_session_t g_sessions[KEEL_TLS_MAX_SESSIONS];


/* mbedTLS hardware entropy hook (MBEDTLS_ENTROPY_HARDWARE_ALT):
 * routes both PSA Crypto and mbedtls_entropy to the pluggable Ada
 * Entropy_Source callback with zero OS or MCU coupling.
 */
int mbedtls_hardware_poll(void *data, unsigned char *output, size_t len, size_t *olen) {
    (void)data;
    if (olen == NULL) {
        return MBEDTLS_ERR_ENTROPY_SOURCE_FAILED;
    }
    *olen = 0;
    if (g_active_entropy_fn == NULL) {
        return MBEDTLS_ERR_ENTROPY_SOURCE_FAILED;
    }
    if (g_active_entropy_fn(g_active_entropy_ctx, output, len) != 0) {
        return MBEDTLS_ERR_ENTROPY_SOURCE_FAILED;
    }
    *olen = len;
    return 0;
}

static int keel_entropy_poll(void *data, unsigned char *output, size_t len, size_t *olen) {
    keel_tls_session_t *s = (keel_tls_session_t *)data;
    keel_tls_entropy_fn fn = (s != NULL && s->entropy_fn != NULL)
        ? s->entropy_fn : g_active_entropy_fn;
    void *ctx = (s != NULL && s->entropy_fn != NULL)
        ? s->entropy_ctx : g_active_entropy_ctx;

    *olen = 0;
    if (fn == NULL) {
        return MBEDTLS_ERR_ENTROPY_SOURCE_FAILED;
    }
    if (fn(ctx, output, len) != 0) {
        return MBEDTLS_ERR_ENTROPY_SOURCE_FAILED;
    }
    *olen = len;
    return 0;
}

/* mbedTLS BIO send wrapper */
static int keel_bio_send(void *ctx, const unsigned char *buf, size_t len) {
    keel_tls_session_t *s = (keel_tls_session_t *)ctx;
    int r;
    if (s == NULL || s->send_fn == NULL) {
        return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
    }
    r = s->send_fn(s->bio_ctx, buf, len);
    if (r > 0) {
        return r;
    }
    if (r == -1) {
        return MBEDTLS_ERR_SSL_WANT_WRITE;
    }
    if (r == -2) {
        return MBEDTLS_ERR_SSL_CONN_EOF;
    }
    return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
}

/* mbedTLS BIO recv wrapper */
static int keel_bio_recv(void *ctx, unsigned char *buf, size_t len) {
    keel_tls_session_t *s = (keel_tls_session_t *)ctx;
    int r;
    if (s == NULL || s->recv_fn == NULL) {
        return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
    }
    r = s->recv_fn(s->bio_ctx, buf, len);
    if (r > 0) {
        return r;
    }
    if (r == 0) {
        return 0;
    }
    if (r == -1) {
        return MBEDTLS_ERR_SSL_WANT_READ;
    }
    if (r == -2) {
        return MBEDTLS_ERR_SSL_CONN_EOF;
    }
    return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
}

static int keel_tls_ensure_pool(void) {
    if (!g_pool_ready) {
        return keel_tls_pool_init(g_default_pool, sizeof(g_default_pool));
    }
    return KEEL_TLS_OK;
}

int keel_tls_pool_init(uint8_t *pool_buf, size_t pool_len) {
    if (pool_buf == NULL || pool_len < 16384U) {
        return KEEL_TLS_BAD_ARG;
    }
    if (!g_pool_ready) {
        mbedtls_memory_buffer_alloc_init(pool_buf, pool_len);
        (void)mbedtls_platform_set_time(keel_mbedtls_time);
        g_pool_ready = 1;
    }
    return KEEL_TLS_OK;
}

void keel_tls_pool_usage(size_t *cur_used, size_t *max_used) {
    size_t cur_blocks = 0;
    size_t max_blocks = 0;
    if (!g_pool_ready) {
        if (cur_used != NULL) *cur_used = 0;
        if (max_used != NULL) *max_used = 0;
        return;
    }
#if defined(MBEDTLS_MEMORY_DEBUG)
    mbedtls_memory_buffer_alloc_cur_get(cur_used, &cur_blocks);
    mbedtls_memory_buffer_alloc_max_get(max_used, &max_blocks);
#else
    (void)cur_blocks;
    (void)max_blocks;
    if (cur_used != NULL) *cur_used = 0;
    if (max_used != NULL) *max_used = 0;
#endif
}

static void keel_tls_free_session(keel_tls_session_t *s) {
    mbedtls_ssl_free(&s->ssl);
    mbedtls_ssl_config_free(&s->conf);
    mbedtls_x509_crt_free(&s->cacert);
    if (s->has_client_cred) {
        mbedtls_x509_crt_free(&s->clicert);
        mbedtls_pk_free(&s->pkey);
    }
    if (s->use_secure_element) {
        keel_tls_se_unbind((int)(s - g_sessions));
    }
    mbedtls_ctr_drbg_free(&s->ctr_drbg);
    mbedtls_entropy_free(&s->entropy);
    memset(s, 0, sizeof(*s));
}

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
    int *out_mbedtls_err)
{
    int slot = -1;
    int i;
    int ret;
    keel_tls_session_t *s;
    char host_buf[256];
    static const unsigned char pers[] = "keel_net_tls";

    if (out_mbedtls_err != NULL) {
        *out_mbedtls_err = 0;
    }
    if (out_slot == NULL || send_fn == NULL || recv_fn == NULL || entropy_fn == NULL) {
        return KEEL_TLS_BAD_ARG;
    }
    if (hostname_len >= sizeof(host_buf)) {
        return KEEL_TLS_BAD_ARG;
    }

    /* Register entropy before psa_crypto_init() in case PSA seeds RNG */
    g_active_entropy_fn = entropy_fn;
    g_active_entropy_ctx = entropy_ctx;
    g_active_clock_fn = clock_fn;
    g_active_clock_ctx = clock_ctx;

    ret = keel_tls_ensure_pool();
    if (ret != KEEL_TLS_OK) {
        return ret;
    }
    if (!g_psa_ready) {
        /* SE driver registration is only allowed before psa_crypto_init. */
        if (keel_tls_se_register() != KEEL_TLS_OK) {
            return KEEL_TLS_BAD_ARG;
        }
        if (psa_crypto_init() != PSA_SUCCESS) {
            return KEEL_TLS_NO_MEM;
        }
        g_psa_ready = 1;
    }

    for (i = 0; i < KEEL_TLS_MAX_SESSIONS; i++) {
        if (!g_sessions[i].in_use) {
            slot = i;
            break;
        }
    }
    if (slot < 0) {
        return KEEL_TLS_NO_SLOT;
    }

    s = &g_sessions[slot];
    memset(s, 0, sizeof(*s));
    s->in_use = 1;
    s->send_fn = send_fn;
    s->recv_fn = recv_fn;
    s->bio_ctx = bio_ctx;
    s->entropy_fn = entropy_fn;
    s->entropy_ctx = entropy_ctx;
    s->clock_fn = clock_fn;
    s->clock_ctx = clock_ctx;

    mbedtls_ssl_init(&s->ssl);
    mbedtls_ssl_config_init(&s->conf);
    mbedtls_x509_crt_init(&s->cacert);
    mbedtls_x509_crt_init(&s->clicert);
    mbedtls_pk_init(&s->pkey);
    mbedtls_ctr_drbg_init(&s->ctr_drbg);
    mbedtls_entropy_init(&s->entropy);

    ret = mbedtls_entropy_add_source(
        &s->entropy, keel_entropy_poll, s, 32, MBEDTLS_ENTROPY_SOURCE_STRONG);
    if (ret != 0) {
        if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
        keel_tls_free_session(s);
        return KEEL_TLS_IO_ERR;
    }

    ret = mbedtls_ctr_drbg_seed(
        &s->ctr_drbg, mbedtls_entropy_func, &s->entropy, pers, sizeof(pers) - 1U);
    if (ret != 0) {
        if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
        keel_tls_free_session(s);
        return KEEL_TLS_IO_ERR;
    }

    if (ca_cert != NULL && ca_cert_len > 0U) {
        ret = mbedtls_x509_crt_parse(&s->cacert, ca_cert, ca_cert_len);
        if (ret != 0) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_CERT;
        }
    }

    if (use_secure_element) {
        if (client_cert == NULL || client_cert_len == 0U ||
            (client_key != NULL && client_key_len > 0U) ||
            secure_slot < 0 || secure_slot > 15) {
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_ARG;
        }
        s->has_client_cred = 1;
        s->use_secure_element = 1;
        ret = mbedtls_x509_crt_parse(&s->clicert, client_cert, client_cert_len);
        if (ret != 0) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_CERT;
        }
        ret = keel_tls_se_bind(slot, secure_slot, &s->pkey);
        if (ret != KEEL_TLS_OK) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_CERT;
        }
    } else if (client_cert != NULL && client_cert_len > 0U &&
               client_key != NULL && client_key_len > 0U) {
        s->has_client_cred = 1;
        ret = mbedtls_x509_crt_parse(&s->clicert, client_cert, client_cert_len);
        if (ret != 0) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_CERT;
        }
        ret = mbedtls_pk_parse_key(
            &s->pkey, client_key, client_key_len, NULL, 0,
            mbedtls_ctr_drbg_random, &s->ctr_drbg);
        if (ret != 0) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_CERT;
        }
    }

    ret = mbedtls_ssl_config_defaults(
        &s->conf,
        MBEDTLS_SSL_IS_CLIENT,
        MBEDTLS_SSL_TRANSPORT_STREAM,
        MBEDTLS_SSL_PRESET_DEFAULT);
    if (ret != 0) {
        if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
        keel_tls_free_session(s);
        return KEEL_TLS_NO_MEM;
    }

    if (verify_mode == KEEL_TLS_VERIFY_NONE) {
        mbedtls_ssl_conf_authmode(&s->conf, MBEDTLS_SSL_VERIFY_NONE);
    } else if (verify_mode == KEEL_TLS_VERIFY_OPTIONAL) {
        mbedtls_ssl_conf_authmode(&s->conf, MBEDTLS_SSL_VERIFY_OPTIONAL);
    } else {
        mbedtls_ssl_conf_authmode(&s->conf, MBEDTLS_SSL_VERIFY_REQUIRED);
    }

    if (ca_cert != NULL && ca_cert_len > 0U) {
        mbedtls_ssl_conf_ca_chain(&s->conf, &s->cacert, NULL);
    }
    if (s->has_client_cred) {
        ret = mbedtls_ssl_conf_own_cert(&s->conf, &s->clicert, &s->pkey);
        if (ret != 0) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_CERT;
        }
    }
    if (s->use_secure_element) {
        /* ATECC608B Sign is P-256 / 32-byte digest. Keep TLS 1.2 on
         * SHA-256 ciphersuites so CertificateVerify hashes fit.
         */
        static const int se_suites[] = {
            MBEDTLS_TLS1_3_AES_128_GCM_SHA256,
            MBEDTLS_TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256,
            0
        };
        mbedtls_ssl_conf_ciphersuites(&s->conf, se_suites);
    }

    mbedtls_ssl_conf_rng(&s->conf, mbedtls_ctr_drbg_random, &s->ctr_drbg);

    ret = mbedtls_ssl_setup(&s->ssl, &s->conf);
    if (ret != 0) {
        if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
        keel_tls_free_session(s);
        return KEEL_TLS_NO_MEM;
    }

    if (hostname != NULL && hostname_len > 0U) {
        memcpy(host_buf, hostname, hostname_len);
        host_buf[hostname_len] = '\0';
        ret = mbedtls_ssl_set_hostname(&s->ssl, host_buf);
        if (ret != 0) {
            if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
            keel_tls_free_session(s);
            return KEEL_TLS_BAD_ARG;
        }
    }

    mbedtls_ssl_set_bio(&s->ssl, s, keel_bio_send, keel_bio_recv, NULL);

    *out_slot = slot;
    return KEEL_TLS_OK;
}

int keel_tls_handshake(int slot, uint32_t *out_verify_flags, int *out_mbedtls_err) {
    keel_tls_session_t *s;
    int ret;

    if (out_verify_flags != NULL) *out_verify_flags = 0;
    if (out_mbedtls_err != NULL) *out_mbedtls_err = 0;

    if (slot < 0 || slot >= KEEL_TLS_MAX_SESSIONS || !g_sessions[slot].in_use) {
        return KEEL_TLS_NOT_OPEN;
    }

    s = &g_sessions[slot];
    g_active_clock_fn = s->clock_fn;
    g_active_clock_ctx = s->clock_ctx;
    g_active_entropy_fn = s->entropy_fn;
    g_active_entropy_ctx = s->entropy_ctx;

    ret = mbedtls_ssl_handshake(&s->ssl);
    if (ret == 0) {
        if (out_verify_flags != NULL) {
            *out_verify_flags = mbedtls_ssl_get_verify_result(&s->ssl);
        }
        return KEEL_TLS_OK;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_READ) {
        return KEEL_TLS_WANT_READ;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_WRITE) {
        return KEEL_TLS_WANT_WRITE;
    }
    if (out_verify_flags != NULL) {
        *out_verify_flags = mbedtls_ssl_get_verify_result(&s->ssl);
    }
    if (out_mbedtls_err != NULL) {
        *out_mbedtls_err = ret;
    }
    if (ret == MBEDTLS_ERR_X509_CERT_VERIFY_FAILED) {
        return KEEL_TLS_VERIFY_FAIL;
    }
    if (ret == MBEDTLS_ERR_SSL_CONN_EOF || ret == MBEDTLS_ERR_SSL_PEER_CLOSE_NOTIFY) {
        return KEEL_TLS_CONN_RESET;
    }
    return KEEL_TLS_HANDSHAKE;
}

int keel_tls_read(int slot, uint8_t *buf, size_t len, size_t *out_got, int *out_mbedtls_err) {
    keel_tls_session_t *s;
    int ret;

    if (out_got != NULL) *out_got = 0;
    if (out_mbedtls_err != NULL) *out_mbedtls_err = 0;

    if (slot < 0 || slot >= KEEL_TLS_MAX_SESSIONS || !g_sessions[slot].in_use) {
        return KEEL_TLS_NOT_OPEN;
    }
    if (buf == NULL || len == 0U) {
        return KEEL_TLS_OK;
    }

    s = &g_sessions[slot];
    g_active_clock_fn = s->clock_fn;
    g_active_clock_ctx = s->clock_ctx;

    ret = mbedtls_ssl_read(&s->ssl, buf, len);
    if (ret > 0) {
        if (out_got != NULL) *out_got = (size_t)ret;
        return KEEL_TLS_OK;
    }
    if (ret == 0 || ret == MBEDTLS_ERR_SSL_PEER_CLOSE_NOTIFY) {
        return KEEL_TLS_EOF;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_READ) {
        return KEEL_TLS_WANT_READ;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_WRITE) {
        return KEEL_TLS_WANT_WRITE;
    }
    if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
    if (ret == MBEDTLS_ERR_SSL_CONN_EOF) {
        return KEEL_TLS_CONN_RESET;
    }
    return KEEL_TLS_IO_ERR;
}

int keel_tls_write(int slot, const uint8_t *buf, size_t len, size_t *out_sent, int *out_mbedtls_err) {
    keel_tls_session_t *s;
    int ret;

    if (out_sent != NULL) *out_sent = 0;
    if (out_mbedtls_err != NULL) *out_mbedtls_err = 0;

    if (slot < 0 || slot >= KEEL_TLS_MAX_SESSIONS || !g_sessions[slot].in_use) {
        return KEEL_TLS_NOT_OPEN;
    }
    if (buf == NULL || len == 0U) {
        return KEEL_TLS_OK;
    }

    s = &g_sessions[slot];
    g_active_clock_fn = s->clock_fn;
    g_active_clock_ctx = s->clock_ctx;

    ret = mbedtls_ssl_write(&s->ssl, buf, len);
    if (ret > 0) {
        if (out_sent != NULL) *out_sent = (size_t)ret;
        return KEEL_TLS_OK;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_READ) {
        return KEEL_TLS_WANT_READ;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_WRITE) {
        return KEEL_TLS_WANT_WRITE;
    }
    if (out_mbedtls_err != NULL) *out_mbedtls_err = ret;
    if (ret == MBEDTLS_ERR_SSL_CONN_EOF || ret == MBEDTLS_ERR_SSL_PEER_CLOSE_NOTIFY) {
        return KEEL_TLS_CONN_RESET;
    }
    return KEEL_TLS_IO_ERR;
}

size_t keel_tls_avail(int slot) {
    if (slot < 0 || slot >= KEEL_TLS_MAX_SESSIONS || !g_sessions[slot].in_use) {
        return 0;
    }
    return mbedtls_ssl_get_bytes_avail(&g_sessions[slot].ssl);
}

void keel_tls_close(int slot) {
    keel_tls_session_t *s;
    if (slot < 0 || slot >= KEEL_TLS_MAX_SESSIONS || !g_sessions[slot].in_use) {
        return;
    }
    s = &g_sessions[slot];
    (void)mbedtls_ssl_close_notify(&s->ssl);
    keel_tls_free_session(s);
}
