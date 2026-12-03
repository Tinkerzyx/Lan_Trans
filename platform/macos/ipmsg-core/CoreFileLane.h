#import <Foundation/Foundation.h>
#import "CoreProviders.h"
#import "LanTransIPCore.h"
#import "CoreHost.h"
@interface LTIPFileLane:NSObject
@property(assign) uint64_t context;
- (instancetype)initWithProviders:(LT_ICProviders *)providers peer:(NSData *)peer key:(NSData *)der address:(uint32_t)address port:(uint16_t)port udp:(int)udp listener:(int)listener generation:(uint64_t)generation host:(id<LTIPCoreHost>)host;
- (BOOL)receive:(NSData *)packet;
- (int32_t)command:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path;
- (int32_t)tick;
- (NSDictionary *)takeOutbound;
- (BOOL)outboundCurrent:(NSDictionary *)wire;
- (BOOL)sendOutbound:(NSDictionary *)wire perform:(void (^)(void))send;
- (void)stop;
@end
