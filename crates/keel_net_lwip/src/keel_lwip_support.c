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
int memcmp(const void *a, const void *b, size_t n);
size_t strlen(const char *s);
int strncmp(const char *a, const char *b, size_t n);
int atoi(const char *s);
void *memmove(void *dst, const void *src, size_t n);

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


int memcmp(const void *a, const void *b, size_t n)
{
    const uint8_t *x = (const uint8_t *)a;
    const uint8_t *y = (const uint8_t *)b;
    while (n-- > 0) {
        if (*x != *y) {
            return (int)*x - (int)*y;
        }
        x++;
        y++;
    }
    return 0;
}

size_t strlen(const char *s)
{
    size_t n = 0;
    while (s[n] != '\0') {
        n++;
    }
    return n;
}

int strncmp(const char *a, const char *b, size_t n)
{
    while (n-- > 0) {
        unsigned char x = (unsigned char)*a;
        unsigned char y = (unsigned char)*b;
        if (x != y) {
            return (int)x - (int)y;
        }
        if (x == 0) {
            return 0;
        }
        a++;
        b++;
    }
    return 0;
}

int atoi(const char *s)
{
    int v = 0;
    int neg = 0;
    while (*s == ' ' || (*s >= '\t' && *s <= '\r')) {
        s++;
    }
    if (*s == '-' || *s == '+') {
        neg = (*s == '-');
        s++;
    }
    while (*s >= '0' && *s <= '9') {
        v = v * 10 + (*s - '0');
        s++;
    }
    return neg ? -v : v;
}

void *memmove(void *dst, const void *src, size_t n)
{
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    if (d == s || n == 0) {
        return dst;
    }
    if (d < s) {
        while (n-- > 0) {
            *d++ = *s++;
        }
    } else {
        d += n;
        s += n;
        while (n-- > 0) {
            *--d = *--s;
        }
    }
    return dst;
}
