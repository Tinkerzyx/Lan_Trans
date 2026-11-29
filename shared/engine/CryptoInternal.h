#ifndef LANTRANS_CRYPTO_INTERNAL_H
#define LANTRANS_CRYPTO_INTERNAL_H
#include "CryptoBackend.h"
namespace lt_crypto {
using Random=bool (*)(uint8_t *,uint32_t);
// Test-only dependency seam; no setter, C ABI, CLI or environment override.
#if defined(__GNUC__)
__attribute__((visibility("hidden")))
#endif
int32_t sealWithRandom(const LT_CKey *,const LT_CKey *,const uint8_t *,uint32_t,
                       uint8_t *,uint32_t,uint32_t *,Random);
}
#endif
