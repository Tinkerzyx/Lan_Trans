#ifndef LANTRANS_CRYPTO_BACKEND_H
#define LANTRANS_CRYPTO_BACKEND_H
// Private link-time platform boundary, not a public callback/override ABI.
#include "Crypto.h"
namespace lt_crypto {
void wipe(void *bytes,uint32_t length) noexcept;
struct Buffer;
namespace backend {
bool keyInfo(const LT_CKey *,uint8_t modulus[256]);
bool sign(const LT_CKey *,const uint8_t *,uint32_t,uint8_t signature[256]);
bool verify(const LT_CKey *,const uint8_t *,uint32_t,const uint8_t signature[256]);
bool wrap(const LT_CKey *,const uint8_t key[32],uint8_t wrapped[256]);
bool unwrap(const LT_CKey *,const uint8_t wrapped[256],uint8_t key[32]);
bool ctr(const uint8_t key[32],const uint8_t iv[16],const uint8_t *,uint32_t,uint8_t *);
bool random(uint8_t *,uint32_t);
}
}
#endif
