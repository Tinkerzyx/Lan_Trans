#ifndef LANTRANS_IP_CORE_PROVIDERS_H
#define LANTRANS_IP_CORE_PROVIDERS_H
#include <stdint.h>
#include "../../../shared/engine/Chat.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_ICProviders LT_ICProviders;
/* Internal owned adapter. Setup/trust calls must be externally serialized;
   Chat construction is before workers start, packet state has its own lane.
   Stop/free every Chat context before releasing this provider. */
int32_t LT_ICProvidersCreate(LT_ICProviders **out,const char **reason);
void LT_ICProvidersFree(LT_ICProviders *providers);
const uint8_t *LT_ICProvidersIdentity(const LT_ICProviders *providers);
int32_t LT_ICProvidersPublicKey(const LT_ICProviders *,uint8_t *,uint32_t,uint32_t *);
/* Internal offline crypto seam. Same serial owner/Store; no private-key export.
   Check is read-only. Confirm requires an exact displayed SHA256 fingerprint;
   the caller must obtain explicit confirmation, never auto-confirm a wire key.
   Peer is canonical LT3 (68 ASCII bytes); DER is canonical RSA2048 public only.
   Check: state=0 unknown/1 pinned; BUFFER reports 64 hex fingerprint bytes.
   Other failure clears state/length/fingerprint. No plaintext events or network.
 */
int32_t LT_ICProvidersCheckPeer(LT_ICProviders *,const uint8_t *,uint32_t,
    const uint8_t *,uint32_t,uint32_t *state,uint8_t *,uint32_t,uint32_t *);
int32_t LT_ICProvidersConfirmPeer(LT_ICProviders *,const uint8_t *,uint32_t,
    const uint8_t *,uint32_t,const uint8_t *fingerprint,uint32_t fingerprint_length);
enum { LT_IC_SIGN=1, LT_IC_VERIFY=2, LT_IC_SEAL=3, LT_IC_OPEN=4 };
/* Full IPDict primitives, not a message authentication/session API: semantic
   sender/recipient, endpoint and replay checks must be wired before UI delivery.
   SIGN uses own Store key and requires NULL/0 peer+DER. Other operations require
   a Store-pinned exact peer+DER (no self-key fallback). Rechecks pin every call.
   Input/output must not overlap. Frame/output max60000; no partial output.
   BUFFER reports required size; every other failure zeroes length/output.
   NULL/0 query maps to BUFFER after crypto validation; never returns plaintext.
 */
int32_t LT_ICProvidersTransform(LT_ICProviders *,uint32_t operation,
    const uint8_t *peer,uint32_t peer_length,const uint8_t *der,uint32_t der_length,
    const uint8_t *frame,uint32_t frame_length,uint8_t *,uint32_t,uint32_t *);
/* Shared existing key-exchange codec, chat-only local capability declaration. */
int32_t LT_ICProvidersPublicAnswer(const LT_ICProviders *,uint8_t *,uint32_t,uint32_t *);
int32_t LT_ICProvidersDecodeAnswerCapabilities(const uint8_t *,uint32_t,uint8_t *,uint32_t,uint32_t *,uint32_t *);
int32_t LT_ICProvidersDecodeAnswer(const uint8_t *,uint32_t,uint8_t *,uint32_t,uint32_t *);
int32_t LT_ICProvidersValidRequest(const uint8_t *,uint32_t);
/* Owned Chat context pins a validated peer key; borrows the provider's own key.
   Free before ProvidersFree. All ChatState operations belong to one lane.
   Configure before workers start. No auto-confirm or mutable peer replacement. */
typedef struct LT_ICChat LT_ICChat;
int32_t LT_ICProvidersCreateChat(LT_ICProviders *,const uint8_t *,uint32_t,
    const uint8_t *,uint32_t,const uint8_t *host,uint32_t host_length,
    const LT_DEndpoint *,uint32_t start_packet,uint64_t now_ms,LT_ICChat **);
LT_Chat *LT_ICChatState(LT_ICChat *);
void LT_ICChatFree(LT_ICChat *);
#ifdef LANTRANS_IPCORE_TESTING
/* Never compiled into the production library. Uses real Store in a test dir. */
int32_t LT_ICProvidersCreateTest(const uint8_t *,uint32_t,LT_ICProviders **out,const char **reason);
#endif
#ifdef __cplusplus
}
#endif
#endif
