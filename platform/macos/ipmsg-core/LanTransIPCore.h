#ifndef LANTRANS_IP_CORE_H
#define LANTRANS_IP_CORE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_IPCore LT_IPCore;
enum { LT_IC_OK=0, LT_IC_ARGUMENT=1, LT_IC_LIMIT=2, LT_IC_BUFFER=3,
       LT_IC_EMPTY=4, LT_IC_NOT_READY=5, LT_IC_ERROR=6, LT_IC_BUSY=7 };
enum { LT_IC_BLOCKED=1, LT_IC_OFFER=2, LT_IC_MESSAGE=3, LT_IC_DIAGNOSTIC=4, LT_IC_STOPPED=5, LT_IC_PREPARED=6 };
typedef struct LT_ICEvent {
    uint64_t size, generation;
    uint32_t kind, file_id, file_type, text_length;
} LT_ICEvent;
/* Experimental integration target, not yet the production transport. Calls and
   upstream host events are serialized internally. Free must not race public
   calls/use-after-free. No external callbacks, borrowed data or runtime identity
   overrides. 128 events, 64KiB/event, 4MiB queue. Start remains NOT_READY before
   upstream Config/Keychain/socket access, even after Prepare. */
int32_t LT_ICCreate(LT_IPCore **out);
void LT_ICFree(LT_IPCore *core);
/* Explicitly binds real MacIdentity and the existing ChatStore production path.
   Synchronous, may read/create its existing private key; call off the UI thread.
   One prepared handle per process, released by Stop/Free. No network starts. */
int32_t LT_ICPrepare(LT_IPCore *core);
int32_t LT_ICCopyIdentity(LT_IPCore *,uint8_t *,uint32_t,uint32_t *);
int32_t LT_ICCopyPublicKey(LT_IPCore *,uint8_t *,uint32_t,uint32_t *);
/* In-memory display profile only, not an identity override. Entry bytes use
   the original encoder for offline inspection; no send or legacy persistence. */
int32_t LT_ICSetProfile(LT_IPCore *,const uint8_t *name,uint32_t length);
int32_t LT_ICCopyEntryProfile(LT_IPCore *,uint8_t *,uint32_t,uint32_t *);
int32_t LT_ICStart(LT_IPCore *core);
/* Stop discards queued events, advances generation, detaches host, then emits
   STOPPED. Idempotent. Stopped handles reject start/parse. No network I/O was started. */
int32_t LT_ICStop(LT_IPCore *core);
/* Original legacy offer parser only; not a network/authentication boundary.
   Explicit UTF-8 length, no NUL. Parse failure publishes no partial events. */
int32_t LT_ICParseOffers(LT_IPCore *core,const uint8_t *bytes,uint32_t length);
/* Copies first event. BUFFER reports required text length and retains event.
   EMPTY/other failures clear event/length. Pop consumes the current event only for its matching generation. */
int32_t LT_ICRead(LT_IPCore *core,LT_ICEvent *event,uint8_t *text,uint32_t capacity,uint32_t *length);
int32_t LT_ICPop(LT_IPCore *core,uint64_t generation);
/* V1 event ABI above stays 32 bytes. V2 copies concatenated UTF-8 code, text,
   peer; lengths give independent spans. Status never implies authentication.
   sequence+generation are required for atomic consumption under concurrency.
   V1 Read/Pop callers must still serialize their pair; use V2 for concurrent readers. */
typedef struct LT_ICEvent2 {
    uint32_t struct_size, abi_version;
    uint64_t generation, sequence, size;
    uint32_t kind, file_id, file_type, code_length, text_length, peer_length;
    int32_t status;
    uint32_t reserved;
} LT_ICEvent2;
int32_t LT_ICRead2(LT_IPCore *,LT_ICEvent2 *,uint8_t *,uint32_t,uint32_t *);
int32_t LT_ICPop2(LT_IPCore *,uint64_t generation,uint64_t sequence);

#ifdef __cplusplus
}
#endif
#endif
