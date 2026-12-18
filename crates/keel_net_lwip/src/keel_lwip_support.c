/* SPDX-License-Identifier: Apache-2.0 */
/* Freestanding replacements for the few libc functions lwIP's core calls,
 * so the shim links on any MCU runtime without a C library, and a
 * deterministic pseudo-random source (xorshift32) that board glue can
 * reseed through keel_lwip_seed().
 */
#include <stddef.h>
#include <stdint.h>

void *memcpy(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);

void *memcpy(void *dst, const void *src, size_t n)
{
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    while (n-- > 0) {
        *d++ = *s++;
    }
    return dst;
}

void *memset(void *dst, int c, size_t n)
{
    uint8_t *d = (uint8_t *)dst;
    while (n-- > 0) {
        *d++ = (uint8_t)c;
    }
    return dst;
}

static uint32_t g_rng = 0x6D2B79F5u;
static volatile uint32_t g_asserts = 0;

void keel_lwip_seed(uint32_t seed);
unsigned int keel_lwip_rand(void);
void keel_lwip_assert_failed(void);
uint32_t keel_lwip_asserts(void);

void keel_lwip_seed(uint32_t seed)
{
    g_rng = (seed != 0u) ? seed : 0x6D2B79F5u;
}

unsigned int keel_lwip_rand(void)
{
    uint32_t x = g_rng;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    g_rng = x;
    return (unsigned int)x;
}

void keel_lwip_assert_failed(void)
{
    g_asserts++;
}

uint32_t keel_lwip_asserts(void)
{
    return g_asserts;
}
