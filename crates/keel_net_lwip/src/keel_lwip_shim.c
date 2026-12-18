/* SPDX-License-Identifier: Apache-2.0 */
/* Portable C99 shim between Ada Keel.Net.LWIP and lwIP 2.2.1.
 *
 * One lwIP stack (NO_SYS, raw API) with one Ethernet netif whose
 * frames go through Ada callbacks to a Keel.Net.Link. Eight socket
 * slots. Received TCP bytes stay in lwIP pbufs chained on the slot
 * until Pull copies them out and calls tcp_recved, so TCP's window
 * gives backpressure. Received UDP datagrams are queued the same way
 * (bounded per slot). Callbacks only move bytes; they never call Ada
 * application code.
 */
#include "keel_lwip_shim.h"

#include <string.h>

#include "lwip/dhcp.h"
#include "lwip/etharp.h"
#include "lwip/init.h"
#include "lwip/netif.h"
#include "lwip/pbuf.h"
#include "lwip/tcp.h"
#include "lwip/timeouts.h"
#include "lwip/udp.h"
#include "netif/ethernet.h"

#define KEEL_LWIP_FRAME_MAX 1518
#define KEEL_LWIP_RX_PER_POLL 16
#define KEEL_LWIP_UDP_QUEUE_BYTES 4096
#define KEEL_LWIP_UDP_QUEUE_COUNT 8

typedef struct {
    uint8_t used;
    uint8_t kind;
    uint8_t state;
    uint8_t reason;
    uint8_t peer_closed;   /* FIN received */
    uint8_t close_asked;   /* Close requested by the caller */
    struct tcp_pcb *tcp;   /* connection or listening pcb */
    struct udp_pcb *udp;
    struct pbuf *rx_head;  /* TCP: received, not yet pulled */
    struct pbuf *rx_tail;
    struct pbuf *uq_head;  /* UDP: queued datagrams */
    struct pbuf *uq_tail;
    uint16_t uq_bytes;
    uint8_t uq_count;
} slot_t;

static slot_t g_slots[KEEL_LWIP_SLOTS];
static struct netif g_netif;
static int g_open = 0;
static int g_inited = 0;
static int g_dhcp = 0;
static int g_link_up = 0;
static uint32_t g_now_ms = 0;
static keel_lwip_tx_fn g_tx = NULL;
static keel_lwip_rx_fn g_rx = NULL;
static void *g_ctx = NULL;
static uint8_t g_frame[KEEL_LWIP_FRAME_MAX];

/* Called by lwIP timers */
uint32_t sys_now(void)
{
    return g_now_ms;
}

static void ip4_from_bytes(ip4_addr_t *out, const uint8_t b[4])
{
    IP4_ADDR(out, b[0], b[1], b[2], b[3]);
}

static void ip4_to_bytes(const ip4_addr_t *in, uint8_t b[4])
{
    uint32_t a = ip4_addr_get_u32(in);
    b[0] = (uint8_t)(a & 0xffu);
    b[1] = (uint8_t)((a >> 8) & 0xffu);
    b[2] = (uint8_t)((a >> 16) & 0xffu);
    b[3] = (uint8_t)((a >> 24) & 0xffu);
}

static int slot_ok(int slot)
{
    return slot >= 0 && slot < KEEL_LWIP_SLOTS && g_slots[slot].used;
}

/* ---------------- netif ---------------- */

static err_t link_output(struct netif *netif, struct pbuf *p)
{
    uint16_t len;
    LWIP_UNUSED_ARG(netif);
    if (g_tx == NULL || p->tot_len > KEEL_LWIP_FRAME_MAX) {
        return ERR_IF;
    }
    len = pbuf_copy_partial(p, g_frame, p->tot_len, 0);
    if (len != p->tot_len) {
        return ERR_BUF;
    }
    if (g_tx(g_ctx, g_frame, len) != 0) {
        /* Link busy or down: lwIP's TCP retransmission resends */
        return ERR_IF;
    }
    return ERR_OK;
}

static err_t netif_init_cb(struct netif *netif)
{
    netif->name[0] = 'k';
    netif->name[1] = 'l';
    netif->mtu = 1500;
    netif->hwaddr_len = ETH_HWADDR_LEN;
    netif->output = etharp_output;
    netif->linkoutput = link_output;
    netif->flags = NETIF_FLAG_BROADCAST | NETIF_FLAG_ETHARP | NETIF_FLAG_ETHERNET;
    return ERR_OK;
}

/* ---------------- TCP callbacks ---------------- */

static void rx_append(slot_t *s, struct pbuf *p)
{
    if (s->rx_head == NULL) {
        s->rx_head = p;
    } else {
        pbuf_cat(s->rx_tail, p);
    }
    s->rx_tail = p;
    while (s->rx_tail->next != NULL) {
        s->rx_tail = s->rx_tail->next;
    }
}

static void rx_free(slot_t *s)
{
    if (s->rx_head != NULL) {
        pbuf_free(s->rx_head);
    }
    s->rx_head = NULL;
    s->rx_tail = NULL;
}

static err_t on_recv(void *arg, struct tcp_pcb *pcb, struct pbuf *p, err_t err)
{
    slot_t *s = (slot_t *)arg;
    LWIP_UNUSED_ARG(pcb);
    if (s == NULL) {
        if (p != NULL) {
            pbuf_free(p);
        }
        return ERR_OK;
    }
    if (err != ERR_OK) {
        if (p != NULL) {
            pbuf_free(p);
        }
        return ERR_OK;
    }
    if (p == NULL) {
        s->peer_closed = 1;
        return ERR_OK;
    }
    rx_append(s, p);
    /* tcp_recved is called when Pull hands the bytes to Ada */
    return ERR_OK;
}

static void on_err(void *arg, err_t err)
{
    slot_t *s = (slot_t *)arg;
    if (s == NULL) {
        return;
    }
    s->tcp = NULL; /* the pcb is already freed */
    if (s->close_asked) {
        s->state = KEEL_LWIP_ST_CLOSED;
        return;
    }
    if (s->state == KEEL_LWIP_ST_CONNECTING && err == ERR_RST) {
        s->reason = KEEL_LWIP_R_REFUSED;
    } else if (err == ERR_RST) {
        s->reason = KEEL_LWIP_R_RESET;
    } else if (err == ERR_ABRT && s->state == KEEL_LWIP_ST_CONNECTING) {
        s->reason = KEEL_LWIP_R_TIMEOUT;
    } else {
        s->reason = KEEL_LWIP_R_RESET;
    }
    s->state = KEEL_LWIP_ST_FAILED;
}

static err_t on_connected(void *arg, struct tcp_pcb *pcb, err_t err)
{
    slot_t *s = (slot_t *)arg;
    LWIP_UNUSED_ARG(pcb);
    if (s != NULL && err == ERR_OK && s->state == KEEL_LWIP_ST_CONNECTING) {
        s->state = KEEL_LWIP_ST_CONNECTED;
    }
    return ERR_OK;
}

static void setup_conn(slot_t *s, struct tcp_pcb *pcb)
{
    s->tcp = pcb;
    tcp_arg(pcb, s);
    tcp_recv(pcb, on_recv);
    tcp_err(pcb, on_err);
}

static err_t on_accept(void *arg, struct tcp_pcb *newpcb, err_t err)
{
    slot_t *s = (slot_t *)arg;
    if (s == NULL || newpcb == NULL || err != ERR_OK) {
        if (newpcb != NULL) {
            tcp_abort(newpcb);
            return ERR_ABRT;
        }
        return ERR_VAL;
    }
    if (s->state != KEEL_LWIP_ST_LISTENING) {
        tcp_abort(newpcb);
        return ERR_ABRT;
    }
    /* One connection per listening slot, as on the W5500: the
     * listening pcb goes away with the first accepted peer. */
    if (s->tcp != NULL) {
        tcp_close((struct tcp_pcb *)s->tcp);
    }
    setup_conn(s, newpcb);
    s->state = KEEL_LWIP_ST_CONNECTED;
    tcp_backlog_accepted(newpcb);
    return ERR_OK;
}

/* ---------------- UDP datagram queue ---------------- */

#define KEEL_LWIP_UDP_NODES (KEEL_LWIP_SLOTS * KEEL_LWIP_UDP_QUEUE_COUNT)

typedef struct dgram {
    struct dgram *next;
    struct pbuf *p;
    ip4_addr_t addr;
    uint16_t port;
} dgram_t;

static dgram_t g_dgrams[KEEL_LWIP_UDP_NODES];
static dgram_t *g_dgram_free = NULL;
static int g_dgram_init = 0;

typedef struct {
    dgram_t *head;
    dgram_t *tail;
} uq_t;

/* Per-slot queue heads, kept beside the slots (slot_t has no pointer
 * to dgram_t to keep the declaration order simple). */
static uq_t g_uq[KEEL_LWIP_SLOTS];

static void dgrams_reset(void)
{
    int i;
    for (i = 0; i < KEEL_LWIP_UDP_NODES - 1; i++) {
        g_dgrams[i].next = &g_dgrams[i + 1];
    }
    g_dgrams[KEEL_LWIP_UDP_NODES - 1].next = NULL;
    g_dgram_free = &g_dgrams[0];
    g_dgram_init = 1;
}

static void uq_clear(int slot)
{
    uq_t *q = &g_uq[slot];
    while (q->head != NULL) {
        dgram_t *d = q->head;
        q->head = d->next;
        pbuf_free(d->p);
        d->next = g_dgram_free;
        g_dgram_free = d;
    }
    q->tail = NULL;
    g_slots[slot].uq_bytes = 0;
    g_slots[slot].uq_count = 0;
}

static void on_udp(void *arg, struct udp_pcb *pcb, struct pbuf *p,
                   const ip_addr_t *addr, uint16_t port)
{
    slot_t *s = (slot_t *)arg;
    dgram_t *d;
    int idx;
    LWIP_UNUSED_ARG(pcb);
    if (p == NULL) {
        return;
    }
    if (s == NULL || !s->used || addr == NULL || !IP_IS_V4(addr)) {
        pbuf_free(p);
        return;
    }
    idx = (int)(s - g_slots);
    if (g_dgram_free == NULL
        || s->uq_count >= KEEL_LWIP_UDP_QUEUE_COUNT
        || (uint32_t)s->uq_bytes + p->tot_len > KEEL_LWIP_UDP_QUEUE_BYTES) {
        pbuf_free(p); /* queue full: drop, as UDP allows */
        return;
    }
    d = g_dgram_free;
    g_dgram_free = d->next;
    d->next = NULL;
    d->p = p;
    ip4_addr_copy(d->addr, *ip_2_ip4(addr));
    d->port = port;
    if (g_uq[idx].head == NULL) {
        g_uq[idx].head = d;
    } else {
        g_uq[idx].tail->next = d;
    }
    g_uq[idx].tail = d;
    s->uq_bytes = (uint16_t)(s->uq_bytes + p->tot_len);
    s->uq_count++;
}

/* ---------------- open / close / poll ---------------- */

int keel_lwip_open(const uint8_t mac[6], int dhcp,
                   const uint8_t ip[4], const uint8_t mask[4],
                   const uint8_t gw[4],
                   keel_lwip_tx_fn tx_fn, keel_lwip_rx_fn rx_fn, void *ctx)
{
    ip4_addr_t a, m, g;
    int i;
    if (g_open) {
        return KEEL_LWIP_IN_USE;
    }
    if (mac == NULL || tx_fn == NULL || rx_fn == NULL) {
        return KEEL_LWIP_BAD_ARG;
    }
    if (!g_inited) {
        lwip_init();
        g_inited = 1;
    }
    if (!g_dgram_init) {
        dgrams_reset();
    }
    for (i = 0; i < KEEL_LWIP_SLOTS; i++) {
        memset(&g_slots[i], 0, sizeof(g_slots[i]));
        g_uq[i].head = NULL;
        g_uq[i].tail = NULL;
    }
    g_tx = tx_fn;
    g_rx = rx_fn;
    g_ctx = ctx;
    g_dhcp = dhcp ? 1 : 0;
    g_link_up = 0;

    if (g_dhcp) {
        IP4_ADDR(&a, 0, 0, 0, 0);
        IP4_ADDR(&m, 0, 0, 0, 0);
        IP4_ADDR(&g, 0, 0, 0, 0);
    } else {
        ip4_from_bytes(&a, ip);
        ip4_from_bytes(&m, mask);
        ip4_from_bytes(&g, gw);
    }
    if (netif_add(&g_netif, &a, &m, &g, NULL, netif_init_cb, ethernet_input) == NULL) {
        return KEEL_LWIP_IO_ERR;
    }
    memcpy(g_netif.hwaddr, mac, ETH_HWADDR_LEN);
    netif_set_default(&g_netif);
    netif_set_up(&g_netif);
    if (g_dhcp) {
        if (dhcp_start(&g_netif) != ERR_OK) {
            netif_remove(&g_netif);
            return KEEL_LWIP_NO_MEM;
        }
    }
    g_open = 1;
    return KEEL_LWIP_OK;
}

static void slot_release_pcbs(int idx)
{
    slot_t *s = &g_slots[idx];
    if (s->tcp != NULL) {
        if (s->state == KEEL_LWIP_ST_LISTENING) {
            tcp_arg(s->tcp, NULL);
            tcp_accept(s->tcp, NULL);
            tcp_close(s->tcp);
        } else {
            tcp_arg(s->tcp, NULL);
            tcp_recv(s->tcp, NULL);
            tcp_err(s->tcp, NULL);
            tcp_abort(s->tcp);
        }
        s->tcp = NULL;
    }
    if (s->udp != NULL) {
        udp_recv(s->udp, NULL, NULL);
        udp_remove(s->udp);
        s->udp = NULL;
    }
    rx_free(s);
    uq_clear(idx);
}

void keel_lwip_close(void)
{
    int i;
    if (!g_open) {
        return;
    }
    for (i = 0; i < KEEL_LWIP_SLOTS; i++) {
        slot_release_pcbs(i);
        memset(&g_slots[i], 0, sizeof(g_slots[i]));
    }
    if (g_dhcp) {
        dhcp_release_and_stop(&g_netif);
    }
    netif_set_link_down(&g_netif);
    netif_set_down(&g_netif);
    netif_remove(&g_netif);
    g_open = 0;
    g_tx = NULL;
    g_rx = NULL;
}

int keel_lwip_poll(uint32_t now_ms, int link_up)
{
    int n;
    int rc = KEEL_LWIP_OK;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    g_now_ms = now_ms;
    if (link_up && !g_link_up) {
        g_link_up = 1;
        netif_set_link_up(&g_netif);
    } else if (!link_up && g_link_up) {
        g_link_up = 0;
        netif_set_link_down(&g_netif);
    }
    for (n = 0; n < KEEL_LWIP_RX_PER_POLL; n++) {
        int len = g_rx(g_ctx, g_frame, KEEL_LWIP_FRAME_MAX);
        struct pbuf *p;
        if (len < 0) {
            rc = KEEL_LWIP_IO_ERR;
            break;
        }
        if (len == 0) {
            break;
        }
        if (len > KEEL_LWIP_FRAME_MAX) {
            continue;
        }
        p = pbuf_alloc(PBUF_RAW, (uint16_t)len, PBUF_POOL);
        if (p == NULL) {
            break; /* out of pbufs: the frame is dropped */
        }
        if (pbuf_take(p, g_frame, (uint16_t)len) != ERR_OK) {
            pbuf_free(p);
            break;
        }
        if (g_netif.input(p, &g_netif) != ERR_OK) {
            pbuf_free(p);
        }
    }
    sys_check_timeouts();
    return rc;
}

int keel_lwip_link_state(void)
{
    if (!g_open || !netif_is_link_up(&g_netif)) {
        return 0;
    }
    if (g_dhcp) {
        return dhcp_supplied_address(&g_netif) ? 2 : 1;
    }
    return ip4_addr_isany_val(*netif_ip4_addr(&g_netif)) ? 1 : 2;
}

void keel_lwip_address(uint8_t ip[4])
{
    if (!g_open) {
        memset(ip, 0, 4);
        return;
    }
    ip4_to_bytes(netif_ip4_addr(&g_netif), ip);
}

/* ---------------- slots ---------------- */

int keel_lwip_slot_acquire(int kind)
{
    int i;
    if (!g_open) {
        return -1;
    }
    for (i = 0; i < KEEL_LWIP_SLOTS; i++) {
        slot_t *s = &g_slots[i];
        if (s->used) {
            continue;
        }
        memset(s, 0, sizeof(*s));
        if (kind == KEEL_LWIP_TCP) {
            s->tcp = tcp_new_ip_type(IPADDR_TYPE_V4);
            if (s->tcp == NULL) {
                return -1;
            }
        } else if (kind == KEEL_LWIP_UDP) {
            s->udp = udp_new_ip_type(IPADDR_TYPE_V4);
            if (s->udp == NULL) {
                return -1;
            }
            udp_recv(s->udp, on_udp, s);
        } else {
            return -1;
        }
        s->used = 1;
        s->kind = (uint8_t)kind;
        s->state = KEEL_LWIP_ST_OPENING;
        return i;
    }
    return -1;
}

void keel_lwip_slot_release(int slot)
{
    if (!slot_ok(slot)) {
        return;
    }
    slot_release_pcbs(slot);
    memset(&g_slots[slot], 0, sizeof(g_slots[slot]));
}

int keel_lwip_tcp_connect(int slot, const uint8_t ip[4], uint16_t port)
{
    slot_t *s;
    ip_addr_t to;
    err_t e;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_TCP || g_slots[slot].tcp == NULL) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    IP_ADDR4(&to, ip[0], ip[1], ip[2], ip[3]);
    tcp_arg(s->tcp, s);
    tcp_recv(s->tcp, on_recv);
    tcp_err(s->tcp, on_err);
    e = tcp_connect(s->tcp, &to, port, on_connected);
    if (e != ERR_OK) {
        return (e == ERR_MEM || e == ERR_BUF) ? KEEL_LWIP_NO_MEM : KEEL_LWIP_IO_ERR;
    }
    s->state = KEEL_LWIP_ST_CONNECTING;
    return KEEL_LWIP_OK;
}

int keel_lwip_tcp_listen(int slot, uint16_t port)
{
    slot_t *s;
    struct tcp_pcb *l;
    err_t e = ERR_OK;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_TCP || g_slots[slot].tcp == NULL) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    e = tcp_bind(s->tcp, IP_ANY_TYPE, port);
    if (e != ERR_OK) {
        return (e == ERR_USE) ? KEEL_LWIP_IN_USE : KEEL_LWIP_BAD_ARG;
    }
    l = tcp_listen_with_backlog_and_err(s->tcp, 1, &e);
    if (l == NULL) {
        return KEEL_LWIP_NO_MEM;
    }
    s->tcp = l; /* the original pcb is freed by tcp_listen */
    tcp_arg(l, s);
    tcp_accept(l, on_accept);
    s->state = KEEL_LWIP_ST_LISTENING;
    return KEEL_LWIP_OK;
}

int keel_lwip_udp_bind(int slot, uint16_t port)
{
    slot_t *s;
    err_t e;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_UDP || g_slots[slot].udp == NULL) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    e = udp_bind(s->udp, IP_ANY_TYPE, port);
    if (e != ERR_OK) {
        return (e == ERR_USE) ? KEEL_LWIP_IN_USE : KEEL_LWIP_BAD_ARG;
    }
    s->state = KEEL_LWIP_ST_CONNECTED;
    return KEEL_LWIP_OK;
}

int keel_lwip_slot_close(int slot)
{
    slot_t *s;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot)) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    s->close_asked = 1;
    if (s->kind == KEEL_LWIP_TCP && s->tcp != NULL) {
        if (s->state == KEEL_LWIP_ST_LISTENING) {
            tcp_arg(s->tcp, NULL);
            tcp_accept(s->tcp, NULL);
            tcp_close(s->tcp);
            s->tcp = NULL;
        } else {
            tcp_arg(s->tcp, NULL);
            tcp_recv(s->tcp, NULL);
            tcp_err(s->tcp, NULL);
            if (tcp_close(s->tcp) != ERR_OK) {
                tcp_abort(s->tcp);
            }
            s->tcp = NULL;
        }
    }
    if (s->udp != NULL) {
        udp_recv(s->udp, NULL, NULL);
        udp_remove(s->udp);
        s->udp = NULL;
    }
    rx_free(s);
    uq_clear(slot);
    s->state = KEEL_LWIP_ST_CLOSED;
    return KEEL_LWIP_OK;
}

void keel_lwip_slot_state(int slot, int *state, int *reason)
{
    slot_t *s;
    *state = KEEL_LWIP_ST_CLOSED;
    *reason = KEEL_LWIP_R_OK;
    if (!slot_ok(slot)) {
        return;
    }
    s = &g_slots[slot];
    if (s->kind == KEEL_LWIP_TCP && s->tcp != NULL && s->state != KEEL_LWIP_ST_FAILED) {
        if (s->state == KEEL_LWIP_ST_LISTENING) {
            /* stays listening until on_accept */
        } else if (s->state == KEEL_LWIP_ST_CONNECTED || s->state == KEEL_LWIP_ST_CLOSING) {
            enum tcp_state st = s->tcp->state;
            if (s->peer_closed && s->rx_head == NULL) {
                s->state = KEEL_LWIP_ST_CLOSED;
            } else if (st != ESTABLISHED && st != CLOSE_WAIT) {
                s->state = KEEL_LWIP_ST_CLOSING;
            } else if (s->peer_closed) {
                /* FIN seen but unread data remains: still readable */
                s->state = KEEL_LWIP_ST_CONNECTED;
            }
        }
    }
    *state = s->state;
    *reason = (s->state == KEEL_LWIP_ST_FAILED) ? s->reason : KEEL_LWIP_R_OK;
}

int keel_lwip_tcp_pull(int slot, uint8_t *buf, uint16_t len, uint16_t *got)
{
    slot_t *s;
    uint16_t n;
    *got = 0;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_TCP) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    if (s->rx_head == NULL || len == 0) {
        return KEEL_LWIP_OK;
    }
    n = (s->rx_head->tot_len < len) ? s->rx_head->tot_len : len;
    n = pbuf_copy_partial(s->rx_head, buf, n, 0);
    s->rx_head = pbuf_free_header(s->rx_head, n);
    if (s->rx_head == NULL) {
        s->rx_tail = NULL;
    }
    if (s->tcp != NULL && n > 0) {
        tcp_recved(s->tcp, n);
    }
    *got = n;
    return KEEL_LWIP_OK;
}

int keel_lwip_tcp_push(int slot, const uint8_t *buf, uint16_t len, uint16_t *sent)
{
    slot_t *s;
    uint16_t n;
    err_t e;
    *sent = 0;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_TCP) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    if (s->tcp == NULL || s->state == KEEL_LWIP_ST_FAILED) {
        return KEEL_LWIP_OK;
    }
    if (s->state != KEEL_LWIP_ST_CONNECTED && s->state != KEEL_LWIP_ST_CLOSING) {
        return KEEL_LWIP_OK;
    }
    n = tcp_sndbuf(s->tcp);
    if (n > len) {
        n = len;
    }
    if (n == 0) {
        return KEEL_LWIP_OK;
    }
    e = tcp_write(s->tcp, buf, n, TCP_WRITE_FLAG_COPY);
    if (e == ERR_MEM) {
        return KEEL_LWIP_OK; /* try again next poll */
    }
    if (e != ERR_OK) {
        return KEEL_LWIP_IO_ERR;
    }
    tcp_output(s->tcp);
    *sent = n;
    return KEEL_LWIP_OK;
}

uint16_t keel_lwip_udp_pending(int slot)
{
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_UDP) {
        return 0;
    }
    if (g_uq[slot].head == NULL) {
        return 0;
    }
    return g_uq[slot].head->p->tot_len;
}

int keel_lwip_udp_pull(int slot, uint8_t *buf, uint16_t len, uint16_t *got,
                       uint8_t from[4], uint16_t *port)
{
    slot_t *s;
    dgram_t *d;
    uint16_t n;
    *got = 0;
    memset(from, 0, 4);
    *port = 0;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_UDP) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    d = g_uq[slot].head;
    if (d == NULL) {
        return KEEL_LWIP_WOULD_BLOCK;
    }
    n = (d->p->tot_len < len) ? d->p->tot_len : len;
    if (n > 0) {
        pbuf_copy_partial(d->p, buf, n, 0);
    }
    ip4_to_bytes(&d->addr, from);
    *port = d->port;
    *got = n;
    g_uq[slot].head = d->next;
    if (g_uq[slot].head == NULL) {
        g_uq[slot].tail = NULL;
    }
    s->uq_bytes = (uint16_t)(s->uq_bytes - d->p->tot_len);
    s->uq_count--;
    pbuf_free(d->p);
    d->next = g_dgram_free;
    g_dgram_free = d;
    return KEEL_LWIP_OK;
}

int keel_lwip_udp_push(int slot, const uint8_t *buf, uint16_t len,
                       const uint8_t to[4], uint16_t port)
{
    slot_t *s;
    struct pbuf *p;
    ip_addr_t dst;
    err_t e;
    if (!g_open) {
        return KEEL_LWIP_NOT_OPEN;
    }
    if (!slot_ok(slot) || g_slots[slot].kind != KEEL_LWIP_UDP || g_slots[slot].udp == NULL) {
        return KEEL_LWIP_BAD_ARG;
    }
    s = &g_slots[slot];
    p = pbuf_alloc(PBUF_TRANSPORT, len, PBUF_RAM);
    if (p == NULL) {
        return KEEL_LWIP_WOULD_BLOCK;
    }
    if (len > 0 && pbuf_take(p, buf, len) != ERR_OK) {
        pbuf_free(p);
        return KEEL_LWIP_IO_ERR;
    }
    IP_ADDR4(&dst, to[0], to[1], to[2], to[3]);
    e = udp_sendto(s->udp, p, &dst, port);
    pbuf_free(p);
    if (e == ERR_MEM) {
        return KEEL_LWIP_WOULD_BLOCK;
    }
    if (e == ERR_RTE) {
        return KEEL_LWIP_IO_ERR;
    }
    return (e == ERR_OK) ? KEEL_LWIP_OK : KEEL_LWIP_IO_ERR;
}
