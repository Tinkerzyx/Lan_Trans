#ifndef LANTRANS_FILE_WIRE_H
#define LANTRANS_FILE_WIRE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Strict single regular file subset. UTF-8 spans copied; no terminators on wire.
   Metadata is uint64; runtime capacity is separately enforced. Output zeroed on failure.
   No content MAC exists in the legacy CTR stream. */
typedef struct LT_FMeta { uint64_t size,mtime; uint32_t file_id,name_length,attribute; uint8_t name[256]; } LT_FMeta;
typedef struct LT_FRequest { uint32_t offer,file_id,packet,mode; uint8_t key[32]; } LT_FRequest;
enum { LT_F_OFFERS = 4096, LT_F_IMAGE = 0x01000000, LT_F_IMAGE_LIMIT = 50 * 1024 * 1024 };
/* Caller-owned zero-initialized state for one trusted peer/key. Authenticate
   identity/key/source before Authorize. Begin cannot replace an active grant.
   Request ordering is scoped ONLY to its offer. End consumes that offer and
   clears its request number, retaining up to 4096 used offer IDs per generation.
   New larger generation clears history; exhausted sessions must reconnect.
   Generation/transfer/FI, monotonic time, 120s lifetime and one-use stay checked. */
typedef struct LT_FGrant {
    uint64_t generation,transfer,created;
    uint32_t offer,file_id,last_replay,phase,used_count;
    uint32_t used_offers[LT_F_OFFERS];
} LT_FGrant;
int32_t LT_FImageValid(const LT_FMeta *);
int32_t LT_FGrantBegin(LT_FGrant *,uint64_t generation,uint64_t transfer,uint32_t offer,uint32_t file_id,uint64_t now_ms);
int32_t LT_FGrantAuthorize(LT_FGrant *,const LT_FRequest *,uint64_t generation,uint64_t transfer,uint64_t now_ms);
void LT_FGrantEnd(LT_FGrant *);
int32_t LT_FName(const uint8_t *,uint32_t);
int32_t LT_FRequestParse(const uint8_t *,uint32_t,uint32_t mode,uint32_t packet,LT_FRequest *);
int32_t LT_FHeaderCheck(const uint8_t *,uint32_t,const LT_FMeta *);
#ifdef __cplusplus
}
#endif
#endif
