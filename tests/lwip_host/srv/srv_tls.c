/* SPDX-License-Identifier: Apache-2.0 */
/* Test only: an mbedTLS TLS 1.3 server behind byte queues, driven by
 * the Ada test over stack B's TCP socket on the virtual wire.
 * Return codes: 0 ok, 1 want more I/O, negative error.
 */
#include <string.h>
#include "mbedtls/ctr_drbg.h"
#include "mbedtls/entropy.h"
#include "mbedtls/pk.h"
#include "mbedtls/ssl.h"
#include "mbedtls/x509_crt.h"
#include "psa/crypto.h"

#define Q_SIZE 65536

typedef struct {
    unsigned char data[Q_SIZE];
    size_t head;
    size_t len;
} queue_t;

static queue_t q_in;   /* ciphertext from the client */
static queue_t q_out;  /* ciphertext to the client */
static int in_eof = 0;

static mbedtls_ssl_context ssl;
static mbedtls_ssl_config conf;
static mbedtls_x509_crt cert;
static mbedtls_pk_context key;
static mbedtls_entropy_context entropy;
static mbedtls_ctr_drbg_context drbg;
static int ready = 0;

static size_t q_put(queue_t *q, const unsigned char *d, size_t n)
{
    size_t i;
    size_t room = Q_SIZE - q->len;
    if (n > room) {
        n = room;
    }
    for (i = 0; i < n; i++) {
        q->data[(q->head + q->len + i) % Q_SIZE] = d[i];
    }
    q->len += n;
    return n;
}

static size_t q_get(queue_t *q, unsigned char *d, size_t n)
{
    size_t i;
    if (n > q->len) {
        n = q->len;
    }
    for (i = 0; i < n; i++) {
        d[i] = q->data[(q->head + i) % Q_SIZE];
    }
    q->head = (q->head + n) % Q_SIZE;
    q->len -= n;
    return n;
}

static int bio_send(void *ctx, const unsigned char *buf, size_t len)
{
    size_t n;
    (void)ctx;
    if (q_out.len == Q_SIZE) {
        return MBEDTLS_ERR_SSL_WANT_WRITE;
    }
    n = q_put(&q_out, buf, len);
    return (int)n;
}

static int bio_recv(void *ctx, unsigned char *buf, size_t len)
{
    (void)ctx;
    if (q_in.len == 0) {
        return in_eof ? 0 : MBEDTLS_ERR_SSL_WANT_READ;
    }
    return (int)q_get(&q_in, buf, len);
}

int srv_init(const char *cert_path, const char *key_path);
int srv_feed(const unsigned char *data, size_t len);
int srv_take(unsigned char *data, size_t max);
int srv_handshake(void);
int srv_read(unsigned char *data, size_t max);
int srv_write(const unsigned char *data, size_t len);

int srv_init(const char *cert_path, const char *key_path)
{
    static const unsigned char pers[] = "keel lwip_host server";
    int ret;
    if (!ready) {
        psa_crypto_init();
        mbedtls_ssl_init(&ssl);
        mbedtls_ssl_config_init(&conf);
        mbedtls_x509_crt_init(&cert);
        mbedtls_pk_init(&key);
        mbedtls_entropy_init(&entropy);
        mbedtls_ctr_drbg_init(&drbg);
        ready = 1;
    } else {
        mbedtls_ssl_free(&ssl);
        mbedtls_ssl_init(&ssl);
    }
    memset(&q_in, 0, sizeof(q_in));
    memset(&q_out, 0, sizeof(q_out));
    in_eof = 0;
    ret = mbedtls_ctr_drbg_seed(&drbg, mbedtls_entropy_func, &entropy,
                               pers, sizeof(pers) - 1);
    if (ret != 0) {
        return ret;
    }
    ret = mbedtls_x509_crt_parse_file(&cert, cert_path);
    if (ret != 0) {
        return ret;
    }
    ret = mbedtls_pk_parse_keyfile(&key, key_path, NULL,
                                  mbedtls_ctr_drbg_random, &drbg);
    if (ret != 0) {
        return ret;
    }
    ret = mbedtls_ssl_config_defaults(&conf, MBEDTLS_SSL_IS_SERVER,
                                     MBEDTLS_SSL_TRANSPORT_STREAM,
                                     MBEDTLS_SSL_PRESET_DEFAULT);
    if (ret != 0) {
        return ret;
    }
    mbedtls_ssl_conf_rng(&conf, mbedtls_ctr_drbg_random, &drbg);
    ret = mbedtls_ssl_conf_own_cert(&conf, &cert, &key);
    if (ret != 0) {
        return ret;
    }
    ret = mbedtls_ssl_setup(&ssl, &conf);
    if (ret != 0) {
        return ret;
    }
    mbedtls_ssl_set_bio(&ssl, NULL, bio_send, bio_recv, NULL);
    return 0;
}

int srv_feed(const unsigned char *data, size_t len)
{
    return (int)q_put(&q_in, data, len);
}

int srv_take(unsigned char *data, size_t max)
{
    return (int)q_get(&q_out, data, max);
}

int srv_handshake(void)
{
    int ret = mbedtls_ssl_handshake(&ssl);
    if (ret == 0) {
        return 0;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_READ || ret == MBEDTLS_ERR_SSL_WANT_WRITE) {
        return 1;
    }
    return -1;
}

int srv_read(unsigned char *data, size_t max)
{
    int ret = mbedtls_ssl_read(&ssl, data, max);
    if (ret > 0) {
        return ret;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_READ || ret == MBEDTLS_ERR_SSL_WANT_WRITE) {
        return 0;
    }
    return -1;
}

int srv_write(const unsigned char *data, size_t len)
{
    int ret = mbedtls_ssl_write(&ssl, data, len);
    if (ret >= 0) {
        return ret;
    }
    if (ret == MBEDTLS_ERR_SSL_WANT_READ || ret == MBEDTLS_ERR_SSL_WANT_WRITE) {
        return 0;
    }
    return -1;
}
