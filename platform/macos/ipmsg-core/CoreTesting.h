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
int32_t LT_ICTestTrace(LT_IPCore *);
int32_t LT_ICTestMessage(LT_IPCore *,const uint8_t *text,uint32_t length);
void LT_ICTestPause(void);
void LT_ICTestResume(void);
void LT_ICTestPending(LT_IPCore *,uint32_t *count,uint32_t *bytes);
int32_t LT_ICTestContext(LT_IPCore *,uint32_t *count,uint32_t *globalBlocks);
int32_t LT_ICTestAddUser(LT_IPCore *);
/* Fixed 60000-byte output capacity required; consumes at most one test packet. */
int32_t LT_ICTestOutput(LT_IPCore *,LT_ICPeerOffer *,uint8_t *,uint32_t,uint32_t *);
/* Loopback-only configuration; exhaust=1 timer slots, 2 worker slots. */
int32_t LT_ICTestEnableFiles(LT_IPCore *,const uint8_t *,uint32_t);
int32_t LT_ICTestFileCommand(LT_IPCore *,uint32_t,uint64_t,const uint8_t *,uint32_t);
int32_t LT_ICTestAnnouncementTarget(LT_IPCore *,uint16_t remote_port);
int32_t LT_ICTestEnableStart(LT_IPCore *,uint16_t requested,uint32_t exhaust);
int32_t LT_ICTestBindLoopback(LT_IPCore *,uint16_t requested,uint16_t *port);
int32_t LT_ICTestStartLoopback(LT_IPCore *,uint16_t *port);
int32_t LT_ICTestDatagram(LT_IPCore *,const uint8_t *,uint32_t,const uint8_t *,uint32_t,uint16_t);
void LT_ICTestDrain(void);
uint64_t LT_ICTestCompleted(void);
int32_t LT_ICTestDelayedSubscription(LT_IPCore *,uint32_t delay_ms);
#ifdef __cplusplus
}
#endif
#endif
