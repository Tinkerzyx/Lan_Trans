#pragma once
#include "CoreProviders.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_ICFileKeys LT_ICFileKeys;
/* Internal only: explicit already-pinned peer, no auto-confirm. Legacy acquisition is exclusive; directory-managed shared acquisition
   allows at most three pinned contexts (two inbox and one outgoing). Context/Engine must stop+free BEFORE ProvidersFree. */
int32_t LT_ICProvidersSharedFileKeys(LT_ICProviders *,const uint8_t *,uint32_t,const uint8_t *,uint32_t,LT_ICFileKeys **);
int32_t LT_ICProvidersFileKeys(LT_ICProviders *,const uint8_t *,uint32_t,const uint8_t *,uint32_t,LT_ICFileKeys **);
const LT_CKey *LT_ICFileOwnKey(const LT_ICFileKeys *);
const LT_CKey *LT_ICFilePeerKey(const LT_ICFileKeys *);
void LT_ICFileKeysFree(LT_ICFileKeys *);
#ifdef __cplusplus
}
#endif
