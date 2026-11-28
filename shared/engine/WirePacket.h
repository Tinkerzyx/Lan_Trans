#ifndef LANTRANS_WIRE_PACKET_H
#define LANTRANS_WIRE_PACKET_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Initial v1 framing only. All spans borrow the input buffer, in bytes.
   No text conversion, identity authentication, decryption or allocation occurs.
   sequence_text must be retained verbatim for the packet-number IV.
   extension contains ALL bytes after the first NUL, including further NULs.
   Callers must keep input alive; output contains offsets rather than pointers.
   On failure output is zeroed. Unknown command/option bits are preserved. */
typedef struct LT_WireSpan { uint32_t offset; uint32_t length; } LT_WireSpan;
typedef struct LT_WirePacket {
    uint32_t sequence;
    uint32_t command;
    LT_WireSpan sequence_text;
    LT_WireSpan user;
    LT_WireSpan host;
    LT_WireSpan body;
    LT_WireSpan extension;
} LT_WirePacket;
/* 0 = success, 1 = invalid arguments/framing, 2 = unsupported version.
   This strict initial subset requires a body NUL, nonempty header fields,
   unsigned decimal uint32 numbers, and a datagram of at most 65507 bytes.
   It is not a replacement for Windows' permissive parser or IPDict parser. */
int32_t LT_WireParseV1(const uint8_t *bytes, uint32_t length, LT_WirePacket *output);
#ifdef __cplusplus
}
#endif
#endif
