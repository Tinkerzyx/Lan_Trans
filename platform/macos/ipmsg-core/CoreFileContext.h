#pragma once
#include "CoreProviders.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_ICFileKeys LT_ICFileKeys;
/* Internal only: explicit already-pinned peer, no auto-confirm. One file context
   per provider for now. Context/Engine must stop+free BEFORE ProvidersFree. */
int32_t LT_ICProvidersFileKeys(LT_ICProviders *,const uint8_t *,uint32_t,const uint8_t *,uint32_t,LT_ICFileKeys **);
const LT_CKey *LT_ICFileOwnKey(const LT_ICFileKeys *);
const LT_CKey *LT_ICFilePeerKey(const LT_ICFileKeys *);
void LT_ICFileKeysFree(LT_ICFileKeys *);
#ifdef __cplusplus
}
#endif
