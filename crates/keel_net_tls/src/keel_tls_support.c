/* SPDX-License-Identifier: Apache-2.0 */
/* Freestanding helpers so Keel.Net.TLS links on MCU runtimes without
 * a C library or heap. Host builds keep libc and only provide the
 * fprintf hook used by MEMORY_DEBUG.
 */
#include <stddef.h>
#include <stdint.h>

#if defined(__arm__) || defined(__riscv) || defined(__XTENSA__)

#include "mbedtls/platform.h"

char *strchr(const char *s, int c);
char *strstr(const char *h, const char *n);
void *calloc(size_t n, size_t size);
void free(void *p);
int keel_tls_fprintf(void *stream, const char *fmt, ...);
int64_t time(int64_t *t);

char *strchr(const char *s, int c)
{
    if (s == NULL) {
        return NULL;
    }
    while (*s != '\0') {
        if ((unsigned char)*s == (unsigned char)c) {
            return (char *)s;
        }
        s++;
    }
    return (c == 0) ? (char *)s : NULL;
}

char *strstr(const char *h, const char *n)
{
    size_t i;
    if (h == NULL || n == NULL) {
        return NULL;
    }
    if (*n == '\0') {
        return (char *)h;
    }
    for (; *h != '\0'; h++) {
        for (i = 0; n[i] != '\0' && h[i] == n[i]; i++) {
        }
        if (n[i] == '\0') {
            return (char *)h;
        }
    }
    return NULL;
}

void *calloc(size_t n, size_t size)
{
    return mbedtls_calloc(n, size);
}

void free(void *p)
{
    mbedtls_free(p);
}

int keel_tls_fprintf(void *stream, const char *fmt, ...)
{
    (void)stream;
    (void)fmt;
    return 0;
}

int64_t time(int64_t *t)
{
    if (t != NULL) {
        *t = 0;
    }
    return 0;
}

#else

#include <stdio.h>
#include <stdarg.h>

int keel_tls_fprintf(void *stream, const char *fmt, ...)
{
    va_list ap;
    int n;
    va_start(ap, fmt);
    n = vfprintf(stream == NULL ? stderr : (FILE *)stream, fmt, ap);
    va_end(ap);
    return n;
}

#endif
