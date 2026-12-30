/*
 * pg106_kif.h - reconstructed interface between PG106/PG106FB and PG106Accel / NMIntelFB.
 * The upstream mx350-macos-driver repository references this header (pascal/bridge/include, SPDX MIT)
 * but does not ship it.  This reconstruction follows the producer side in PascalGPU.cpp
 * (PG106KifABI v1.0: info, vram_alloc, vram_free, surface_wait, newuc) and the consumer usages
 * in PG106Accel/pg106-accel.cpp, pga_logic.h and NMIntelFB/intelfb.cpp.
 */
#pragma once
#include <stdint.h>
#include <stddef.h>

#define PG106_KIF_ABI 0x00010000u
#define PG106_KIF_ABI_ACCEPTS(mine, theirs) \
    ((((uint32_t)(theirs) >> 16) == ((uint32_t)(mine) >> 16)) && (((uint32_t)(theirs) & 0xffffu) == 0u))

/* capability bits (PascalGPU v6.23 publishes CAP_VRAM only) */
#define PG106_KIF_CAP_VRAM    (1u << 0)
#define PG106_KIF_CAP_BAR1    (1u << 1)
#define PG106_KIF_CAP_VM      (1u << 2)
#define PG106_KIF_CAP_COPY    (1u << 3)
#define PG106_KIF_CAP_RELEASE (1u << 4)

/* IOSurface pixel format: 'BGRA' fourcc */
#define PG106_KIF_FMT_BGRA 0x42475241u

/* platform-function names understood by PascalGPU::callPlatformFunction */
#define PG106_KIF_FN_INFO        "org.helios300.pg106.kif.info"
#define PG106_KIF_FN_VRAM_ALLOC  "org.helios300.pg106.kif.vram_alloc"
#define PG106_KIF_FN_VRAM_FREE   "org.helios300.pg106.kif.vram_free"
#define PG106_KIF_FN_VA_ALLOC    "org.helios300.pg106.kif.va_alloc"
#define PG106_KIF_FN_VA_FREE     "org.helios300.pg106.kif.va_free"
#define PG106_KIF_FN_MAP         "org.helios300.pg106.kif.map"
#define PG106_KIF_FN_UNMAP       "org.helios300.pg106.kif.unmap"
#define PG106_KIF_FN_CHAN_OPEN   "org.helios300.pg106.kif.chan_open"
#define PG106_KIF_FN_CHAN_CLOSE  "org.helios300.pg106.kif.chan_close"
#define PG106_KIF_FN_COPY        "org.helios300.pg106.kif.copy"
#define PG106_KIF_FN_FENCE       "org.helios300.pg106.kif.fence"
#define PG106_KIF_FN_RELEASE     "org.helios300.pg106.kif.release"

/* PG106FB <-> accelerator KIF */
#define PG106FB_KIF_FN_INFO  "org.helios300.pg106.fb.info"
#define PG106FB_KIF_FN_FLIP  "org.helios300.pg106.fb.flip"
#define PG106FB_KIF_FLIP_HOME (1u << 0)

/* PG106Accel <-> PG106FB/PG106 callbacks */
#define PG106ACCEL_KIF_FN_FLIP_DONE "org.helios300.pg106accel.kif.flip_done"
#define PG106ACCEL_KIF_FN_EVENT     "org.helios300.pg106accel.kif.event"

/* general-interest messages from PG106 */
#define PG106_KIF_MSG_GPU_OFF 0x10001u
#define PG106_KIF_MSG_GPU_ON  0x10002u

/* pg106_kif_vram flags */
#define PG106_KIF_VRAM_CPU     (1u << 0)
#define PG106_KIF_VRAM_GPU_VA  (1u << 1)
#define PG106_KIF_VRAM_SCANOUT (1u << 2)

/* pg106_kif_map kinds / flags */
#define PG106_KIF_MAP_VRAM     (1u << 0)
#define PG106_KIF_MAP_SYSMEM   (1u << 1)
#define PG106_KIF_MAP_READONLY (1u << 2)

/* pg106_kif_chan kinds */
#define PG106_KIF_CHAN_COPY (1u << 0)

/* pg106_kif_fence ops */
#define PG106_KIF_FENCE_WAIT 1u

/* pg106accel_kif_event events */
#define PG106_KIF_EVENT_LOST 1u

typedef struct pg106_kif_info {
    uint32_t abi, size, caps, ready;
    uint64_t vram_bytes, vram_avail_bytes;
    uint64_t bar1_phys, bar1_bytes, bar1_avail_bytes;
    uint64_t va_base, va_bytes;
    uint32_t page_bytes, pad0;
} pg106_kif_info;

typedef struct pg106_kif_vram {
    uint32_t abi, size;
    uint64_t bytes, align;
    uint32_t flags, pad0;
    uint64_t handle, vram_offset, actual_bytes;
    uint64_t bar1_phys, kva, gpu_va, cookie;
} pg106_kif_vram;

typedef struct pg106_kif_va {
    uint32_t abi, size;
    uint64_t bytes, align;
    uint64_t gpu_va;
    uint32_t epoch, pad0;
} pg106_kif_va;

typedef struct pg106_kif_map {
    uint32_t abi, size;
    uint64_t gpu_va, bytes;
    uint32_t kind, flags;
    uint64_t vram_handle;
    void *md;
    uint64_t pad[4];
} pg106_kif_map;

typedef struct pg106_kif_chan {
    uint32_t abi, size;
    uint32_t kind, pad0;
    void *client;
    uint32_t client_tag, pad1;
    uint64_t chan;
} pg106_kif_chan;

typedef struct pg106_kif_copy {
    uint32_t abi, size;
    uint64_t chan, src_va, dst_va, seqno;
    uint32_t src_pitch, dst_pitch, width_bytes, height;
    uint32_t flags, pad0;
} pg106_kif_copy;

typedef struct pg106_kif_fence {
    uint32_t abi, size;
    uint64_t chan, seqno;
    uint32_t op, pad0, timeout_us, pad1;
} pg106_kif_fence;

typedef struct pg106_kif_release {
    uint32_t abi, size;
    uint64_t chan, gpu_va;
    uint32_t value, pad0;
} pg106_kif_release;

/* PG106FB <-> PG106Accel / NMIntelFB ABI, verified against the official v6.23 binaries:
 *   sizeof(pg106fb_kif_info) = 72, sizeof(pg106fb_kif_flip) = 56,
 *   sizeof(pg106accel_kif_flip_done) = 32, sizeof(pg106accel_kif_event) = 40.
 * (The first reconstruction had padding/field order that did not match the official
 *  binaries: info 80 B, flip cookie at 56 instead of 48, flip_done 24 B, event 24 B.) */
typedef struct pg106fb_kif_info {
    uint32_t abi, size;                    /* 0, 4 */
    uint32_t head, online;                 /* 8, 12 */
    uint32_t width, height, pitch, format; /* 16, 20, 24, 28 */
    uint64_t vram_offset, vram_bytes;      /* 32, 40 */
    uint64_t bar1_phys, kva;               /* 48, 56 */
    uint32_t refresh_us, generation;       /* 64, 68 */
} pg106fb_kif_info;                        /* 72 */

typedef struct pg106fb_kif_flip {
    uint32_t abi, size;                    /* 0, 4 */
    uint64_t vram_offset;                  /* 8 */
    uint32_t width, height;                /* 16, 20 */
    uint32_t pitch, format;                /* 24, 28 */
    uint32_t flags, generation;            /* 32, 36 */
    void *client;                          /* 40 */
    uint64_t cookie;                       /* 48 */
} pg106fb_kif_flip;                        /* 56 */

typedef struct pg106accel_kif_flip_done {
    uint32_t abi, size;                    /* 0, 4 */
    uint64_t cookie;                       /* 8 */
    uint32_t status, pad0;                 /* 16, 20 */
    uint64_t pad1;                         /* 24 */
} pg106accel_kif_flip_done;                /* 32 */

typedef struct pg106accel_kif_event {
    uint32_t abi, size;                    /* 0, 4 */
    uint32_t event, pad0;                  /* 8, 12 */
    uint64_t chan;                         /* 16 */
    void *text;                            /* 24 */
    uint64_t pad1;                         /* 32 */
} pg106accel_kif_event;                    /* 40 */
