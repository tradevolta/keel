/* SPDX-License-Identifier: Apache-2.0 */
/* PSA Crypto secure-element driver. mbedTLS 3.6's runtime SE HAL
 * (psa_register_se_driver) is the plugin path that lets TLS use an
 * opaque key: handshake -> mbedtls_pk_sign -> psa_sign_hash -> this
 * driver's p_sign -> keel_tls_se_sign (Ada / ATECC608B or host model).
 */
#define MBEDTLS_ALLOW_PRIVATE_ACCESS

#include "keel_tls_se.h"
#include "keel_tls_shim.h"

#include "psa/crypto.h"
#include "psa/crypto_extra.h"
#include "psa/crypto_se_driver.h"

#include <string.h>

#define KEEL_SE_LOCATION 1
#define KEEL_SE_KEY_ID_BASE 0x004B4500u /* 'KE' + session slot */

static int g_se_registered = 0;
static mbedtls_svc_key_id_t g_se_keys[KEEL_TLS_MAX_SESSIONS];
static int g_se_bound[KEEL_TLS_MAX_SESSIONS];

static psa_status_t keel_se_validate_slot(
    psa_drv_se_context_t *drv_context,
    void *persistent_data,
    const psa_key_attributes_t *attributes,
    psa_key_creation_method_t method,
    psa_key_slot_number_t key_slot)
{
    (void)drv_context;
    (void)persistent_data;
    (void)attributes;
    (void)method;
    if (key_slot > 15) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    return PSA_SUCCESS;
}

static psa_status_t keel_se_destroy(
    psa_drv_se_context_t *drv_context,
    void *persistent_data,
    psa_key_slot_number_t key_slot)
{
    (void)drv_context;
    (void)persistent_data;
    (void)key_slot;
    /* Provisioned element keys stay in the chip. PSA only drops metadata. */
    return PSA_SUCCESS;
}

static psa_status_t keel_se_sign(
    psa_drv_se_context_t *drv_context,
    psa_key_slot_number_t key_slot,
    psa_algorithm_t alg,
    const uint8_t *p_hash,
    size_t hash_length,
    uint8_t *p_signature,
    size_t signature_size,
    size_t *p_signature_length)
{
    (void)drv_context;
    if (p_signature_length != NULL) {
        *p_signature_length = 0;
    }
    if (!PSA_ALG_IS_ECDSA(alg) && !PSA_ALG_IS_DETERMINISTIC_ECDSA(alg) &&
        alg != PSA_ALG_ECDSA_ANY) {
        return PSA_ERROR_NOT_SUPPORTED;
    }
    /* ATECC608B P-256 Sign takes a 32-byte digest and returns R||S. */
    if (p_hash == NULL || hash_length != 32U || p_signature == NULL) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    if (signature_size < 64U) {
        return PSA_ERROR_BUFFER_TOO_SMALL;
    }
    if (keel_tls_se_sign((unsigned)key_slot, p_hash, hash_length,
                         p_signature, 64U) != 0) {
        return PSA_ERROR_HARDWARE_FAILURE;
    }
    if (p_signature_length != NULL) {
        *p_signature_length = 64U;
    }
    return PSA_SUCCESS;
}

static const psa_drv_se_key_management_t keel_se_km = {
    .p_validate_slot_number = keel_se_validate_slot,
    .p_destroy = keel_se_destroy,
};

static const psa_drv_se_asymmetric_t keel_se_asym = {
    .p_sign = keel_se_sign,
};

static const psa_drv_se_t keel_se_driver = {
    .hal_version = PSA_DRV_SE_HAL_VERSION,
    .persistent_data_size = 0,
    .key_management = &keel_se_km,
    .asymmetric = &keel_se_asym,
};

int keel_tls_se_register(void)
{
    psa_status_t status;
    if (g_se_registered) {
        return KEEL_TLS_OK;
    }
    status = psa_register_se_driver(KEEL_SE_LOCATION, &keel_se_driver);
    if (status != PSA_SUCCESS && status != PSA_ERROR_ALREADY_EXISTS) {
        return KEEL_TLS_BAD_ARG;
    }
    g_se_registered = 1;
    return KEEL_TLS_OK;
}

int keel_tls_se_bind(int session_slot, int se_slot, mbedtls_pk_context *pk)
{
    psa_key_attributes_t attributes = PSA_KEY_ATTRIBUTES_INIT;
    psa_status_t status;
    mbedtls_svc_key_id_t key_id;
    int ret;

    if (session_slot < 0 || session_slot >= KEEL_TLS_MAX_SESSIONS ||
        se_slot < 0 || se_slot > 15 || pk == NULL) {
        return KEEL_TLS_BAD_ARG;
    }

    keel_tls_se_unbind(session_slot);

    key_id = (mbedtls_svc_key_id_t)(KEEL_SE_KEY_ID_BASE + (unsigned)session_slot);
    (void)psa_destroy_key(key_id);

    psa_set_key_id(&attributes, key_id);
    psa_set_key_lifetime(
        &attributes,
        PSA_KEY_LIFETIME_FROM_PERSISTENCE_AND_LOCATION(
            PSA_KEY_PERSISTENCE_DEFAULT, KEEL_SE_LOCATION));
    psa_set_key_type(
        &attributes, PSA_KEY_TYPE_ECC_KEY_PAIR(PSA_ECC_FAMILY_SECP_R1));
    psa_set_key_bits(&attributes, 256);
    psa_set_key_usage_flags(&attributes, PSA_KEY_USAGE_SIGN_HASH);
    psa_set_key_algorithm(&attributes, PSA_ALG_ECDSA(PSA_ALG_ANY_HASH));
    psa_set_key_slot_number(&attributes, (psa_key_slot_number_t)se_slot);

    status = mbedtls_psa_register_se_key(&attributes);
    psa_reset_key_attributes(&attributes);
    if (status != PSA_SUCCESS) {
        return KEEL_TLS_BAD_CERT;
    }

    ret = mbedtls_pk_setup_opaque(pk, key_id);
    if (ret != 0) {
        (void)psa_destroy_key(key_id);
        return KEEL_TLS_BAD_CERT;
    }

    g_se_keys[session_slot] = key_id;
    g_se_bound[session_slot] = 1;
    return KEEL_TLS_OK;
}

void keel_tls_se_unbind(int session_slot)
{
    if (session_slot < 0 || session_slot >= KEEL_TLS_MAX_SESSIONS) {
        return;
    }
    if (g_se_bound[session_slot]) {
        (void)psa_destroy_key(g_se_keys[session_slot]);
        g_se_bound[session_slot] = 0;
        g_se_keys[session_slot] = MBEDTLS_SVC_KEY_ID_INIT;
    }
}
