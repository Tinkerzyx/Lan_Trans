#ifndef LANTRANS_IP_CORE_H
#define LANTRANS_IP_CORE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_IPCore LT_IPCore;
enum { LT_IC_OK=0, LT_IC_ARGUMENT=1, LT_IC_LIMIT=2, LT_IC_BUFFER=3,
       LT_IC_EMPTY=4, LT_IC_NOT_READY=5, LT_IC_ERROR=6 };
enum { LT_IC_BLOCKED=1, LT_IC_OFFER=2, LT_IC_MESSAGE=3, LT_IC_DIAGNOSTIC=4, LT_IC_STOPPED=5 };
typedef struct LT_ICEvent {
    uint64_t size, generation;
    uint32_t kind, file_id, file_type, text_length;
} LT_ICEvent;
/* Experimental offline target, not the production transport. Caller serializes
   calls. No callbacks, borrowed buffers, identity overrides or start of UI.
   Core owns parsed input/events. Up to 128 queued events and 64KiB input.
   This E1 facade cannot enable network/providers; Start returns NOT_READY before
   upstream startup touches Config, CryptoManager, keys, sockets or storage.
   Never free twice or use an invalid/freed handle. */
int32_t LT_ICCreate(LT_IPCore **out);
void LT_ICFree(LT_IPCore *core);
int32_t LT_ICStart(LT_IPCore *core);
/* Stop discards queued events, advances generation, detaches host, then emits
   STOPPED. Idempotent. Stopped handles reject start/parse. No I/O was started. */
int32_t LT_ICStop(LT_IPCore *core);
/* Original legacy offer parser only; not a network/authentication boundary.
   Explicit UTF-8 length, no NUL. Parse failure publishes no partial events. */
int32_t LT_ICParseOffers(LT_IPCore *core,const uint8_t *bytes,uint32_t length);
/* Copies first event. BUFFER reports required text length and retains event.
   EMPTY/failure clears event/length. Pop consumes the current event only for its matching generation. */
int32_t LT_ICRead(LT_IPCore *core,LT_ICEvent *event,uint8_t *text,uint32_t capacity,uint32_t *length);
int32_t LT_ICPop(LT_IPCore *core,uint64_t generation);
#ifdef __cplusplus
}
#endif
#endif
