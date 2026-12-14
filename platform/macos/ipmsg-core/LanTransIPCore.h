#ifndef LANTRANS_IP_CORE_H
#define LANTRANS_IP_CORE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_IPCore LT_IPCore;
enum { LT_IC_OK=0, LT_IC_ARGUMENT=1, LT_IC_LIMIT=2, LT_IC_BUFFER=3,
       LT_IC_EMPTY=4, LT_IC_NOT_READY=5, LT_IC_ERROR=6, LT_IC_BUSY=7 };
/* FILE_EVENT V2 code=file_event, text=local JSON metadata; peer exact68 bytes.
   generation/transfer/total/completed are decimal STRINGS to preserve uint64;
   state/direction/attribute/error are integers, name is UTF8. No paths or body.
   Original-core UI uses checked context-bound commands; directories share
   the same file_event contract and low-byte attribute2. */
enum { LT_IC_BLOCKED=1, LT_IC_OFFER=2, LT_IC_MESSAGE=3, LT_IC_DIAGNOSTIC=4, LT_IC_STOPPED=5, LT_IC_PREPARED=6, LT_IC_FILE_EVENT=7 };
typedef struct LT_ICEvent {
    uint64_t size, generation;
    uint32_t kind, file_id, file_type, text_length;
} LT_ICEvent;
/* Experimental integration target, not yet the production transport. Calls and
   upstream host events are serialized internally. Free must not race public
   calls/use-after-free. No external callbacks, borrowed data or runtime identity
   overrides. 128 events, 64KiB/event, 4MiB queue. Prepare is required before
   Start; the original legacy startup path stays disabled. */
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
/* Experimental peer control. Prepare first. Offer is read-only;
   32 total records / 8 configured peers, unconfirmed offers expire after 2 min.
   Tickets are never reused in-process; do not persist them across launches.
   A ticket binds exact peer/key/endpoint; Confirm requires the displayed 64-byte
   fingerprint and explicit user consent. Known pins still require activation.
   Active peer/key/endpoint cannot be silently changed. Output is zeroed on error.
   ipv4 is 4 network-order bytes; port is host order. Fixed arrays are ASCII with
   no NUL: peer=68 LT3 bytes, fingerprint=64 lowercase hex. */
typedef struct LT_ICPeerOffer {
    uint32_t struct_size, known;
    uint64_t ticket;
    uint8_t ipv4[4];
    uint16_t port, configured;
    uint8_t peer[68], fingerprint[64];
    uint32_t reserved; /* always zero, no implicit trailing padding */
} LT_ICPeerOffer;
int32_t LT_ICOfferPeer(LT_IPCore *,const uint8_t *peer,uint32_t peer_length,
    const uint8_t *public_der,uint32_t der_length,const uint8_t *ipv4,uint32_t address_length,
    uint16_t port,LT_ICPeerOffer *);
int32_t LT_ICPeerAt(LT_IPCore *,uint32_t index,LT_ICPeerOffer *);
int32_t LT_ICPeerCounts(LT_IPCore *,uint32_t *pending,uint32_t *configured);
int32_t LT_ICConfirmPeer(LT_IPCore *,const uint8_t *peer,uint32_t peer_length,
    uint64_t ticket,const uint8_t *fingerprint,uint32_t fingerprint_length);
/* Queues encrypted wire; a running listener pumps it. Same UTF8/NUL/16384 contract
   as existing Chat. A successful queue operation is not a delivery receipt. */
int32_t LT_ICSendTextTo(LT_IPCore *,const uint8_t *peer,uint32_t peer_length,
    const uint8_t *text,uint32_t text_length);
/* Explicit, synchronous startup after Prepare: exclusive IPv4 UDP 0.0.0.0:2425,
   original receive worker and pump. No legacy startup/TCP/automatic trust.
   OK means local transport running, not peer presence/delivery or full product readiness.
   Proactive ENTRY immediately/every10s to active IPv4 broadcasts, bounded peers;
   EXIT best effort on orderly Stop/Free. BUSY on duplicate start or occupied port.
   Bind failure remains PREPARED and retryable; failures after bind close the
   whole session (FAILED); Stop/Free then create+Prepare a new handle. */
/* Same send contract, returns original Chat packet only on successful queueing.
   Output zero on failure. V2 chat_delivered/chat_timeout text is decimal packet,
   peer span is exact68-byte identity. Queueing is not delivery. */
int32_t LT_ICSendTextTracked(LT_IPCore *,const uint8_t *,uint32_t,const uint8_t *,uint32_t,uint32_t *packet);
int32_t LT_ICStart(LT_IPCore *core);
/* Read-only observations, NOT file authorization or local TCP readiness.
   options are host-status bits; crypto is the validated public-answer mask.
   Flags: confirmed pin/lane=1, online matching endpoint=2, host file+encrypted+
   IPDict options=4, modern RSA/AES/SHA256/CTR=8, legacy packet-IV subset=16.
   Caller must bind generation/ticket/revision and separately prepare TCP. */
typedef struct LT_ICPeerFileCapabilities {
    uint32_t struct_size, options, crypto, flags;
    uint64_t generation, ticket, revision;
    uint8_t ipv4[4];
    uint16_t port, reserved;
} LT_ICPeerFileCapabilities;
int32_t LT_ICGetPeerFileCapabilities(LT_IPCore *,uint64_t generation,
    const uint8_t *peer,uint32_t peer_length,LT_ICPeerFileCapabilities *);
/* Local checked context, not a wire structure. Prepare returns OK with state
   0=unavailable, 1=ready, 2=listener/enable failed; error explains 0/2.
   Ready requires confirmed online peer, host file+encrypted+IPDict options,
   legacy packet-IV crypto subset and a successfully bound original TCP lane.
   Repeat Prepare is stable until revocation. Context is process-unique, never
   reused. Capability/ticket/endpoint/online revision changes revoke it. Chat
   remains independent. No advertisement or user-facing activation is implied. */
typedef struct LT_ICFileContext {
    uint32_t struct_size, state;
    int32_t error;
    uint32_t reserved;
    uint64_t generation, ticket, revision, context;
} LT_ICFileContext;
int32_t LT_ICFilesPrepare(LT_IPCore *,uint64_t generation,const uint8_t *peer,
    uint32_t peer_length,LT_ICFileContext *);
/* Same operation/path rules as FileCommand below. Expected snapshot is copied;
   exact context/ticket/revision is rechecked atomically with command admission.
   Raw FileCommand cannot operate on a checked context. */
int32_t LT_ICFileCommandInContext(LT_IPCore *,const LT_ICFileContext *,
    const uint8_t *peer,uint32_t peer_length,uint32_t operation,uint64_t transfer,
    const uint8_t *path,uint32_t path_length,uint64_t *result_transfer);
/* Local directory header inspection only: no network or filesystem access.
   Reuses original Mac attachment parser after bounded framing validation.
   Uses only call-local objects; runs on the caller thread, without coreQueue.
   Four hex bytes include the entire header; max8192. type low byte1/2/3;
   directory/return size must0, return name exactly dot. Names reject paths,
   original doubled-colon mapping is retained. Times fit original uint32.
   Does not authorize a file, validate tree order, or enable directory transfer. */
typedef struct LT_ICDirectoryHeader {
    uint32_t struct_size, type;
    uint64_t size, mtime;
    uint32_t attribute, name_length;
    uint8_t name[256];
} LT_ICDirectoryHeader;
int32_t LT_ICDirectoryHeaderRead(const uint8_t *,uint32_t length,LT_ICDirectoryHeader *);
/* Experimental local file control. generation is from LT_ICGetState (not a UI
   generation), peer exact68-byte currently configured identity. One file peer
   per running handle. Enable prepares TCP only; does NOT advertise/establish
   remote file capability. Caller must negotiate before user-facing activation.
   operation5=offer selected image (regular file, same transfer/path rules as1);
   operation1=offer selected regular file/directory (original-core target; transfer must0; allocates nonreused low63 ID),
   2=save incoming,3=cancel,4=reject. Save/reject bind the published pending offer.
   Path explicit UTF8 <=4096, no NUL; only1/2 use path. Never overwrites targets.
   Completion is asynchronous FILE_EVENT, OK means queued, not transferred.
   Output transfer is cleared on failure; incoming high-bit IDs remain uint64. */
int32_t LT_ICFilesEnable(LT_IPCore *,uint64_t,const uint8_t *,uint32_t);
int32_t LT_ICFileCommand(LT_IPCore *,uint64_t,const uint8_t *,uint32_t,uint32_t,
    uint64_t,const uint8_t *,uint32_t,uint64_t *result_transfer);
/* Unauthenticated discovery presence, independent of explicit trust/Chat state.
   At most512 records. Arrays are length-delimited UTF8/ASCII without NUL.
   flags: online=1, away=2, configured=4 (not an authentication claim).
   last_seen_ms is monotonic process time, not a wall-clock timestamp. */
typedef struct LT_ICPresence {
    uint32_t struct_size, flags, options, reserved;
    uint64_t last_seen_ms;
    uint8_t ipv4[4];
    uint16_t port, name_length, host_length, reserved16;
    uint8_t peer[68], name[256], host[256];
} LT_ICPresence;
typedef struct LT_ICReceiveStats {
    uint32_t struct_size, reserved;
    uint64_t admitted, dropped;
} LT_ICReceiveStats;
int32_t LT_ICPresenceCount(LT_IPCore *,uint32_t *);
int32_t LT_ICPresenceAt(LT_IPCore *,uint32_t,LT_ICPresence *);
int32_t LT_ICGetReceiveStats(LT_IPCore *,LT_ICReceiveStats *);
/* Profile/away announcements have no identity or trust side effects. */
int32_t LT_ICSetAway(LT_IPCore *,uint32_t away);
/* Local visibility only: hidden emits best-effort EXIT and suppresses presence
   announcements/replies. Receive/discovery and existing authenticated lanes stay
   running. Does not promise network anonymity or revoke existing peer trust. */
int32_t LT_ICRefreshContacts(LT_IPCore *);
int32_t LT_ICSetVisible(LT_IPCore *,uint32_t visible);
enum { LT_IC_STATE_NEW=0, LT_IC_STATE_PREPARED=1, LT_IC_STATE_STARTING=2,
       LT_IC_STATE_RUNNING=3, LT_IC_STATE_FAILED=4, LT_IC_STATE_STOPPED=5 };
typedef struct LT_ICState {
    uint32_t struct_size, state;
    int32_t last_start_error;
    uint16_t bound_port, reserved;
    uint64_t generation;
} LT_ICState;
/* Serialized, non-consuming 24-byte snapshot. Does not create Store or sockets.
   bound_port only when RUNNING; generation matches event consumption. */
int32_t LT_ICGetState(LT_IPCore *,LT_ICState *);
/* Stop discards queued events, advances generation, detaches host, then emits
   STOPPED. Idempotent. Stopped handles reject start/parse. Waits for workers and
   timers before closing the socket and Store. */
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

/* Background receive service; identity/key validation and explicit device trust
   precede decrypted business delivery. Inbox commands cannot initiate sends. */
int32_t LT_ICUnselectFiles(LT_IPCore *);
int32_t LT_ICInboxStart(LT_IPCore *);
int32_t LT_ICInboxContext(LT_IPCore *,uint64_t,const uint8_t *,uint32_t,LT_ICFileContext *);
int32_t LT_ICInboxCommand(LT_IPCore *,const LT_ICFileContext *,const uint8_t *,uint32_t,uint32_t,uint64_t,const uint8_t *,uint32_t);


#ifdef __cplusplus
}
#endif
#endif
