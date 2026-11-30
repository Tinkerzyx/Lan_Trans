#ifndef LANTRANS_CHAT_H
#define LANTRANS_CHAT_H
#include "Crypto.h"
#include "Discovery.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_Chat LT_Chat;
enum { LT_CHAT_BODY=16384, LT_CHAT_PENDING=64, LT_CHAT_RECENT=512, LT_CHAT_EVENTS=256 };
enum { LT_CHAT_SEND=1, LT_CHAT_INCOMING=2, LT_CHAT_PENDING_EVENT=3, LT_CHAT_DELIVERED=4, LT_CHAT_FAILED=5 };
typedef struct LT_ChatEvent { uint32_t kind,packet,length; } LT_ChatEvent;
typedef struct LT_ChatStats { uint32_t pending,recent,events; uint64_t received,delivered,duplicates,rejected,conflicts,timeouts,clock_ms; } LT_ChatStats;
/* Single-threaded, one already-trusted peer. Tokens/host copied; key handles
   borrowed until Free. Endpoint is authoritative, not a claimed wire address.
   start_packet=1..INT32_MAX from platform CSPRNG. No identity/key defaults.
   Uses LT_C_* statuses. UTF-8 text excludes NUL, max 16384 bytes; no fallback.
   Tick advances retry/expiry time; receives may expire recent entries.
   Explicit calls use monotonic timestamps; reads do not advance or consume.
   Events are FIFO. Peek(NULL,0) queries, Consume explicitly removes one.
   On failure output event/length cleared, buffers cleared up to 60000 bytes.
   BUFFER reports exact required length. Caller buffers must not overlap input. */
int32_t LT_ChatCreate(const uint8_t *local,uint32_t local_length,const uint8_t *peer,uint32_t peer_length,
 const uint8_t *host,uint32_t host_length,const LT_DEndpoint *endpoint,
 const LT_CKey *own_private,const LT_CKey *trusted_peer,uint32_t start_packet,uint64_t now_ms,LT_Chat **out);
void LT_ChatFree(LT_Chat *);
int32_t LT_ChatSend(LT_Chat *,const uint8_t *body,uint32_t length,uint64_t now_ms,uint32_t *packet);
int32_t LT_ChatReceive(LT_Chat *,const uint8_t *datagram,uint32_t length,const LT_DEndpoint *source,uint64_t now_ms);
/* Optional diagnostic outcome for exactly this receive; legacy Receive keeps
   its original status/counter behavior. AUTH_FAILURE includes all Open failures
   and never reveals decrypted-but-unverified content or RSA padding detail. */
enum { LT_CHAT_RX_ARGUMENT=1, LT_CHAT_RX_SOURCE=2, LT_CHAT_RX_LIMIT=3,
 LT_CHAT_RX_AUTH_FAILURE=4, LT_CHAT_RX_SEMANTIC=5, LT_CHAT_RX_IDENTITY=6,
 LT_CHAT_RX_TEXT=7, LT_CHAT_RX_CONFLICT=8, LT_CHAT_RX_RECEIPT_INVALID=9,
 LT_CHAT_RX_RECEIPT_UNKNOWN_OR_LATE=10, LT_CHAT_RX_MESSAGE=11,
 LT_CHAT_RX_DUPLICATE=12, LT_CHAT_RX_RECEIPT=13, LT_CHAT_RX_INTERNAL=14 };
int32_t LT_ChatReceiveEx(LT_Chat *,const uint8_t *datagram,uint32_t length,
 const LT_DEndpoint *source,uint64_t now_ms,uint32_t *outcome);
int32_t LT_ChatTick(LT_Chat *,uint64_t now_ms);
int32_t LT_ChatPeek(const LT_Chat *,LT_ChatEvent *,uint8_t *bytes,uint32_t capacity,uint32_t *written);
int32_t LT_ChatConsume(LT_Chat *);
int32_t LT_ChatStatus(const LT_Chat *,LT_ChatStats *);
/* Read-only transport deadline for an outstanding encrypted SEND packet.
   Missing/delivered/expired at the state clock: ARGUMENT and *until_ms=0.
   Caller also compares a returned deadline with its monotonic clock; this read
   does not advance time. Same started+10000 window as Receive/Tick. */
int32_t LT_ChatPendingUntil(const LT_Chat *,uint32_t packet,uint64_t *until_ms);
int32_t LT_ChatValidText(const uint8_t *,uint32_t length);
#ifdef __cplusplus
}
#endif
#endif
