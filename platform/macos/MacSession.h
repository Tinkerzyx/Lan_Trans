#ifndef LANTRANS_MAC_SESSION_H
#define LANTRANS_MAC_SESSION_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_MSession LT_MSession;
enum { LT_MS_OK=0,LT_MS_ARGUMENT=1,LT_MS_BUSY=2,LT_MS_LIMIT=3,LT_MS_BUFFER=4,LT_MS_EMPTY=5,LT_MS_MEMORY=6 };
enum { LT_MS_PHASE=1,LT_MS_PEER=2,LT_MS_TRUST=3,LT_MS_READY=4,LT_MS_SENT=5,LT_MS_RECEIVED=6,
 LT_MS_DELIVERED=7,LT_MS_FAILED=8,LT_MS_SEND_REJECTED=9,LT_MS_CLOSED=10 };
enum { LT_MS_DISCONNECT=0,LT_MS_CANCEL=1,LT_MS_INPUT_CLOSED=2 };
typedef struct LT_MSEvent {
 uint64_t sequence,generation,request;
 uint32_t kind,packet,length,phase;
 int32_t exit_code;
 uint32_t peer_id_length,name_length;
 uint8_t peer_id[68],name[256];
} LT_MSEvent;
typedef struct LT_MSSnapshot {
 uint64_t generation;
 uint32_t active,phase,last_success,ever_ready,awaiting_trust;
 uint64_t received,delivered,pending,timeouts,datagrams,ignored,rejected;
 uint32_t outcome_count;
 uint64_t outcomes[64];
} LT_MSSnapshot;
/* One private serial worker owns all sockets/keys/storage/Chat. Public calls
   copy arguments immediately; no borrowed pointers survive the call. Report
   path is diagnostics only; private storage and identity have NO overrides.
   Name is a profile display label, never identity. Production port is 2425.
   Connect returns a unique generation. All later commands must match it.
   Reads copy data; Peek does not consume. Consume requires the exact sequence.
   Caller buffers own copied bytes; no NUL; failure clears output/length.
   Free requests stop without blocking UI; detached worker retains its own
   state until cleanup. No calls may use a handle after Free. Network waits
   are <=50ms; an in-progress system key operation completes before cancellation.
   Events: <=128 / 4MiB, commands <=64 / 1MiB. Overflow ends session explicitly.
   No callbacks into Swift, Apple types or C++ objects across this boundary. */
int32_t LT_MSCreate(const uint8_t *report_path,uint32_t path_length,const uint8_t *display_name,uint32_t name_length,LT_MSession **out);
int32_t LT_MSConnect(LT_MSession *,const uint8_t *ipv4,uint32_t length,uint64_t *generation);
int32_t LT_MSTrust(LT_MSession *,uint64_t generation,uint32_t accept);
int32_t LT_MSSend(LT_MSession *,uint64_t generation,const uint8_t *text,uint32_t length,uint64_t *request);
int32_t LT_MSDisconnect(LT_MSession *,uint64_t generation,uint32_t reason);
int32_t LT_MSStatus(const LT_MSession *,LT_MSSnapshot *out);
int32_t LT_MSPeek(const LT_MSession *,LT_MSEvent *out,uint8_t *bytes,uint32_t capacity,uint32_t *written);
int32_t LT_MSConsume(LT_MSession *,uint64_t sequence);
void LT_MSFree(LT_MSession *);
#ifdef __cplusplus
}
#endif
#endif
