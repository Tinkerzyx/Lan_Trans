#ifndef LANTRANS_IP_CORE_TESTING_H
#define LANTRANS_IP_CORE_TESTING_H
#ifndef LANTRANS_IPCORE_TESTING
#error Test API is excluded from production builds
#endif
#include "LanTransIPCore.h"
#ifdef __cplusplus
extern "C" {
#endif
int32_t LT_ICTestPrepare(LT_IPCore *,const uint8_t *,uint32_t);
int32_t LT_ICTestCallback(LT_IPCore *,uint32_t delay_ms,uint64_t generation,
                        const uint8_t *text,uint32_t length);
int32_t LT_ICTestMessage(LT_IPCore *,const uint8_t *text,uint32_t length);
void LT_ICTestDrain(void);
uint64_t LT_ICTestCompleted(void);
#ifdef __cplusplus
}
#endif
#endif
