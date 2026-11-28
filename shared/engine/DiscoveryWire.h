#ifndef LANTRANS_DISCOVERY_WIRE_H
#define LANTRANS_DISCOVERY_WIRE_H
#include "Discovery.h"
#ifdef __cplusplus
extern "C" {
#endif
enum { LT_D_V1=1, LT_D_IPDICT=2, LT_D_DATAGRAM=4096 };
/* Semantic adapter, separate from framing and from state transitions.
   Only discovery modes 1..4. Actual recvfrom source is authoritative.
   Supports UTF-8 v1 (+ UN/HN/NN overrides) and unencrypted IPDict VER=3.
   Unsupported legacy codepages, cryptographic wrappers or business commands
   explicitly return UNSUPPORTED. No authentication claim.
   Failure zeroes event. Input never retained. One UDP datagram, not a stream. */
int32_t LT_DDecode(const uint8_t *bytes, uint32_t length,
                   const LT_DEndpoint *source, LT_DEvent *event);
/* Development discovery encoder. Always advertises only UTF8/CAPUTF8;
   does not advertise crypto, files, printing or full IPDict messaging.
   event.options is NOT echoed as local capabilities. Caller buffer ownership;
   NULL/0 queries size, BUFFER reports required size with no partial write.
   No extra terminating NUL beyond the v1 body separator is emitted. */
int32_t LT_DEncode(const LT_DEvent *event, uint32_t format,
                   uint8_t *bytes, uint32_t capacity, uint32_t *length);
#ifdef __cplusplus
}
#endif
#endif
