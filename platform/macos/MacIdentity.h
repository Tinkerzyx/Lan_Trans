#ifndef LANTRANS_MAC_IDENTITY_H
#define LANTRANS_MAC_IDENTITY_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
enum { LT_MI_OK=0, LT_MI_ARGUMENT=1, LT_MI_READ=2, LT_MI_UUID=3, LT_MI_HASH=4, LT_MI_BUFFER=5 };
enum { LT_MI_TOKEN_BYTES=68 };
/* macOS 12+; caller-owned buffer, no allocations cross the ABI.
   Success writes exactly 68 ASCII bytes, no NUL; *length=68.
   Too-small buffer (including NULL/0 query): BUFFER and *length=68, no I/O.
   Other failure: *length=0. First min(capacity,68) writable bytes cleared on
   entry/failure; bytes beyond 68 untouched. NULL with nonzero capacity invalid.
   No UUID/token overrides, environment lookup, random or persisted fallback.
   Errors contain only status, never raw hardware values. Not authentication. */
int32_t LT_MacIdentityRead(uint8_t *output, uint32_t capacity, uint32_t *length);
#ifdef __cplusplus
}
#endif
#endif
