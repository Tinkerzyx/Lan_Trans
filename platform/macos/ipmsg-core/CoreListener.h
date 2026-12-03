// Internal listener transaction; caller serializes startup and owns shutdown.
#import "MessageCenter.h"
#import "LanTransIPCore.h"
// Up/broadcast IPv4 interfaces only, deduplicated, max 16. nil on OS/limit failure.
#ifdef __cplusplus
extern "C" {
#endif
NSArray<NSDictionary *> *LTIPBroadcastEndpoints(void);
#ifdef __cplusplus
}
#endif
@interface MessageCenter (LTIPListener)
// address is network byte order; port is host order. No fallback port. TCP uses REUSEADDR for TIME_WAIT, never REUSEPORT; UDP has no reuse.
// Bind/setup failure leaves udpSocket == -1 and can be retried.
- (int32_t)lt_bindTCPAddress:(uint32_t)address port:(uint16_t)port boundPort:(uint16_t *)boundPort;
- (int32_t)lt_bindUDPAddress:(uint32_t)address port:(uint16_t)port boundPort:(uint16_t *)boundPort;
// Call after runtime Stop barrier, before closing the original UDP fd. Best effort.
- (void)lt_sendGoodbyePackets:(NSArray<NSDictionary *> *)packets;
@end
