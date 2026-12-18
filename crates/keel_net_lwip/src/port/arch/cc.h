/* SPDX-License-Identifier: Apache-2.0 */
/* lwIP architecture definitions for Keel.Net.LWIP: portable C99, no OS.
 * Only freestanding headers (stddef, stdint, string) are used; diagnostics
 * and assertions never reach printf, fflush or abort.
 */
#ifndef KEEL_LWIP_ARCH_CC_H
#define KEEL_LWIP_ARCH_CC_H

#define LWIP_NO_CTYPE_H 1

#define LWIP_PLATFORM_DIAG(x)   do { } while (0)
extern void keel_lwip_assert_failed(void);
#define LWIP_PLATFORM_ASSERT(x) do { keel_lwip_assert_failed(); } while (0)

/* Initial sequence numbers and DHCP transaction IDs (RFC 6528 needs
 * unpredictability in production: the board's glue mixes in its RNG). */
extern unsigned int keel_lwip_rand(void);
#define LWIP_RAND() keel_lwip_rand()

#endif /* KEEL_LWIP_ARCH_CC_H */
