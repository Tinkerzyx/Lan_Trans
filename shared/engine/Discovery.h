#ifndef LANTRANS_DISCOVERY_H
#define LANTRANS_DISCOVERY_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_Discovery LT_Discovery;
enum { LT_D_OK=0, LT_D_INVALID=1, LT_D_IGNORED=2, LT_D_LIMIT=3,
       LT_D_MISSING=4, LT_D_CLOCK=5, LT_D_MEMORY=6, LT_D_UNSUPPORTED=7, LT_D_BUFFER=8 };
enum { LT_D_CONTACTS=512, LT_D_TARGETS=256, LT_D_ACTIONS=512, LT_D_TEXT=256 };
/* IPv4 in network byte order as four octets; port is host-order. IPv4 only. */
typedef struct LT_DEndpoint { uint8_t address[4]; uint16_t port; } LT_DEndpoint;
/* Caller supplies validated semantic discovery events and the actual source.
   No implicit NULs. Token is exactly 68 bytes; name/host are UTF-8 <=256 bytes.
   mode: 1 ENTRY, 2 EXIT, 3 ANSWER, 4 NOTIFY. options are informational only. */
typedef struct LT_DEvent {
    uint32_t mode, packet, options;
    uint8_t token[68];
    uint8_t name[LT_D_TEXT], host[LT_D_TEXT];
    uint32_t name_length, host_length;
    LT_DEndpoint source;
} LT_DEvent;
typedef struct LT_DContact {
    uint8_t device_id[71]; /* device- + 64 hex bytes, no terminator */
    LT_DEvent profile;
    uint32_t online;
    uint64_t last_seen_ms;
} LT_DContact;
typedef struct LT_DAction {
    uint32_t mode;
    uint32_t broadcast; /* 1: abstract broadcast request, endpoint zero */
    LT_DEndpoint endpoint;
} LT_DAction;
typedef struct LT_DStats {
    uint32_t contacts, manual_targets, queued_actions;
    uint64_t dropped_actions, clock_ms;
} LT_DStats;
/* Dependency-injected local identity, NOT a production identity provider or
   runtime override. Fixed identities occur only in the separate tests/probe.
   Own handle freed by LT_DFree(NULL allowed), no shared mutable threading. */
int32_t LT_DCreate(const uint8_t *local_token, uint32_t length, uint64_t start_ms, LT_Discovery **out);
void LT_DFree(LT_Discovery *state);
int32_t LT_DReceive(LT_Discovery *state, const LT_DEvent *event, uint64_t now_ms);
int32_t LT_DTick(LT_Discovery *state, uint64_t now_ms);
int32_t LT_DRefresh(LT_Discovery *state, uint64_t now_ms);
int32_t LT_DTarget(LT_Discovery *state, const LT_DEndpoint *endpoint);
/* No clocks or state transitions in read APIs; outputs are copies. */
int32_t LT_DGet(const LT_Discovery *state, uint32_t index, LT_DContact *out);
int32_t LT_DStatus(const LT_Discovery *state, LT_DStats *out);
/* Drains at most capacity actions. NULL/0 is a non-draining count query.
   Failure zeroes count. Array is untouched on invalid arguments. */
int32_t LT_DDrain(LT_Discovery *state, LT_DAction *out, uint32_t capacity, uint32_t *count);
/* Token and endpoint validation available to semantic adapters. */
int32_t LT_DValidEvent(const LT_DEvent *event);
#ifdef __cplusplus
}
#endif
#endif
