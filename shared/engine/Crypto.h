#ifndef LANTRANS_CRYPTO_H
#define LANTRANS_CRYPTO_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_CKey LT_CKey;
enum { LT_C_OK=0, LT_C_ARGUMENT=1, LT_C_FORMAT=2, LT_C_UNSUPPORTED=3,
       LT_C_LIMIT=4, LT_C_CRYPTO=5, LT_C_BUFFER=6, LT_C_MEMORY=7 };
enum { LT_C_MAX_FRAME=60000 };
/* Keys are opaque platform-owned handles, imported/freed by its adapter.
   No Apple/Windows types. Buffers are caller-owned, non-overlapping with inputs.
   On entry/failure the first min(capacity,60000) output bytes are cleared.
   Failure length=0 except BUFFER, which reports exact required capacity.
   NULL/0 queries authenticate Verify/Open before reporting length (OK).
   Seal size queries sign/check size but do not request randomness.
   No NUL written. Sign/Seal accept full IPDict frames; output order preserved.
   Suite: RSA2048/e65537 + PKCS1v1.5 SHA256, AES256 CTR/128-bit big-endian IV.
   Verify returns the authenticated full covered IP2 frame (without SIGN).
   Open returns the complete signed frame only AFTER trusted-key verification.
   Trust/key exchange/persistence is the caller's responsibility, not self-key trust.
   Crypto failures are generic: never expose RSA padding/library error strings. */
int32_t LT_CSign(const LT_CKey *sender_private,const uint8_t *frame,uint32_t length,
                 uint8_t *output,uint32_t capacity,uint32_t *written);
int32_t LT_CVerify(const LT_CKey *trusted_sender,const uint8_t *frame,uint32_t length,
                   uint8_t *output,uint32_t capacity,uint32_t *written);
int32_t LT_CSeal(const LT_CKey *sender_private,const LT_CKey *recipient_public,
                 const uint8_t *frame,uint32_t length,uint8_t *output,uint32_t capacity,uint32_t *written);
/* Same IPDict suite; file-enabled runtime additionally advertises CBC request,
   packet-number file IV and base64 capabilities. Existing Seal bytes unchanged. */
int32_t LT_CSealFile(const LT_CKey *sender_private,const LT_CKey *recipient_public,const uint8_t *frame,uint32_t length,uint8_t *output,uint32_t capacity,uint32_t *written);
int32_t LT_COpen(const LT_CKey *recipient_private,const LT_CKey *trusted_sender,
                 const uint8_t *frame,uint32_t length,uint8_t *output,uint32_t capacity,uint32_t *written);
#ifdef __cplusplus
}
#endif
#endif
