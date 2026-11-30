// Internal listener transaction; caller serializes startup and owns shutdown.
#import "MessageCenter.h"
#import "LanTransIPCore.h"
@interface MessageCenter (LTIPListener)
// address is network byte order; port is host order. No reuse or fallback port.
// Bind/setup failure leaves udpSocket == -1 and can be retried.
- (int32_t)lt_bindUDPAddress:(uint32_t)address port:(uint16_t)port boundPort:(uint16_t *)boundPort;
@end
