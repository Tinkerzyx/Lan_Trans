#ifndef LANTRANS_FILE_WIRE_H
#define LANTRANS_FILE_WIRE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Strict single regular file subset. UTF-8 spans copied; no terminators on wire.
   Metadata is uint64; runtime capacity is separately enforced. Output zeroed on failure.
   No content MAC exists in the legacy CTR stream. */
typedef struct LT_FMeta { uint64_t size,mtime; uint32_t file_id,name_length; uint8_t name[256]; } LT_FMeta;
typedef struct LT_FRequest { uint32_t offer,file_id,packet,mode; uint8_t key[32]; } LT_FRequest;
/* Caller-owned, bounded authorization state for one signed request. Platform
   must authenticate identity/key/source first. Begin cannot replace active grant;
   generation/id, offer/FI, monotonic clock and <=120s lifetime are checked.
   Successful authorization consumes the grant exactly once; End keeps high-water
   replay packet for this peer/session. No pointers or paths stored. */
typedef struct LT_FGrant {uint64_t generation,transfer,created;uint32_t offer,file_id,last_replay,phase;} LT_FGrant;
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
