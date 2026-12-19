/* SPDX-License-Identifier: Apache-2.0 */
/* Static RAM PSA Internal Trusted Storage. No filesystem, no C heap.
 * Holds PSA secure-element key metadata for this process only; the
 * private key itself stays in the element.
 */
#include "psa/internal_trusted_storage.h"

#include <string.h>

#define KEEL_ITS_SLOTS 16
#define KEEL_ITS_MAX   256

typedef struct {
    int used;
    psa_storage_uid_t uid;
    uint32_t size;
    psa_storage_create_flags_t flags;
    uint8_t data[KEEL_ITS_MAX];
} keel_its_slot_t;

static keel_its_slot_t g_its[KEEL_ITS_SLOTS];

static keel_its_slot_t *keel_its_find(psa_storage_uid_t uid)
{
    size_t i;
    for (i = 0; i < KEEL_ITS_SLOTS; i++) {
        if (g_its[i].used && g_its[i].uid == uid) {
            return &g_its[i];
        }
    }
    return NULL;
}

static keel_its_slot_t *keel_its_alloc(void)
{
    size_t i;
    for (i = 0; i < KEEL_ITS_SLOTS; i++) {
        if (!g_its[i].used) {
            return &g_its[i];
        }
    }
    return NULL;
}

psa_status_t psa_its_set(psa_storage_uid_t uid,
                         uint32_t data_length,
                         const void *p_data,
                         psa_storage_create_flags_t create_flags)
{
    keel_its_slot_t *slot;

    if (uid == 0) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    if (data_length > 0 && p_data == NULL) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    if (data_length > KEEL_ITS_MAX) {
        return PSA_ERROR_INSUFFICIENT_STORAGE;
    }
    if (create_flags != PSA_STORAGE_FLAG_NONE &&
        create_flags != PSA_STORAGE_FLAG_WRITE_ONCE) {
        return PSA_ERROR_NOT_SUPPORTED;
    }

    slot = keel_its_find(uid);
    if (slot != NULL) {
        if ((slot->flags & PSA_STORAGE_FLAG_WRITE_ONCE) != 0) {
            return PSA_ERROR_NOT_PERMITTED;
        }
    } else {
        slot = keel_its_alloc();
        if (slot == NULL) {
            return PSA_ERROR_INSUFFICIENT_STORAGE;
        }
        memset(slot, 0, sizeof(*slot));
        slot->used = 1;
        slot->uid = uid;
    }

    slot->size = data_length;
    slot->flags = create_flags;
    if (data_length > 0) {
        memcpy(slot->data, p_data, data_length);
    }
    return PSA_SUCCESS;
}

psa_status_t psa_its_get(psa_storage_uid_t uid,
                         uint32_t data_offset,
                         uint32_t data_length,
                         void *p_data,
                         size_t *p_data_length)
{
    keel_its_slot_t *slot;
    uint32_t avail;

    if (p_data_length != NULL) {
        *p_data_length = 0;
    }
    if (uid == 0) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    slot = keel_its_find(uid);
    if (slot == NULL) {
        return PSA_ERROR_DOES_NOT_EXIST;
    }
    if (data_offset > slot->size) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    avail = slot->size - data_offset;
    if (data_length > avail) {
        data_length = avail;
    }
    if (data_length > 0) {
        if (p_data == NULL) {
            return PSA_ERROR_INVALID_ARGUMENT;
        }
        memcpy(p_data, slot->data + data_offset, data_length);
    }
    if (p_data_length != NULL) {
        *p_data_length = data_length;
    }
    return PSA_SUCCESS;
}

psa_status_t psa_its_get_info(psa_storage_uid_t uid,
                              struct psa_storage_info_t *p_info)
{
    keel_its_slot_t *slot;

    if (uid == 0 || p_info == NULL) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    slot = keel_its_find(uid);
    if (slot == NULL) {
        return PSA_ERROR_DOES_NOT_EXIST;
    }
    p_info->size = slot->size;
    p_info->flags = slot->flags;
    return PSA_SUCCESS;
}

psa_status_t psa_its_remove(psa_storage_uid_t uid)
{
    keel_its_slot_t *slot;

    if (uid == 0) {
        return PSA_ERROR_INVALID_ARGUMENT;
    }
    slot = keel_its_find(uid);
    if (slot == NULL) {
        return PSA_ERROR_DOES_NOT_EXIST;
    }
    if ((slot->flags & PSA_STORAGE_FLAG_WRITE_ONCE) != 0) {
        return PSA_ERROR_NOT_PERMITTED;
    }
    memset(slot, 0, sizeof(*slot));
    return PSA_SUCCESS;
}
