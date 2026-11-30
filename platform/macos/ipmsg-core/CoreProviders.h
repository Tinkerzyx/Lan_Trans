#ifndef LANTRANS_IP_CORE_PROVIDERS_H
#define LANTRANS_IP_CORE_PROVIDERS_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct LT_ICProviders LT_ICProviders;
/* Internal owned adapter, only accessed on the core serial queue. */
int32_t LT_ICProvidersCreate(LT_ICProviders **out,const char **reason);
void LT_ICProvidersFree(LT_ICProviders *providers);
const uint8_t *LT_ICProvidersIdentity(const LT_ICProviders *providers);
int32_t LT_ICProvidersPublicKey(const LT_ICProviders *,uint8_t *,uint32_t,uint32_t *);
#ifdef LANTRANS_IPCORE_TESTING
/* Never compiled into the production library. Uses real Store in a test dir. */
int32_t LT_ICProvidersCreateTest(const uint8_t *,uint32_t,LT_ICProviders **out,const char **reason);
#endif
#ifdef __cplusplus
}
#endif
#endif
