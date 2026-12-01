// Internal Objective-C seam. No AppControl, window, updater or production provider.
#import <Foundation/Foundation.h>
#include <stdint.h>
@class RecvMessage;
@protocol LTIPCoreHost <NSObject>
- (BOOL)coreNetworkReady;
- (NSString *)coreHostName;
- (uint32_t)coreIPv4Address;
- (void)coreReport:(NSString *)code text:(NSString *)text;
- (void)coreReceivedMessage:(RecvMessage *)message;
@optional
- (void)coreFileEvent:(NSDictionary *)event peer:(NSString *)peer;
- (void)coreChatStatus:(NSString *)code peer:(NSString *)peer packet:(uint32_t)packet;
- (void)coreAuthenticatedText:(NSString *)text peer:(NSString *)peer;
@end
static inline void LTIPReport(id<LTIPCoreHost> host, NSString *code, NSString *text) {
    [host coreReport:code text:text];
}
