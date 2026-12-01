// Internal state owner; configure before workers start, provider outlives Stop.
#import <Foundation/Foundation.h>
#import "CoreHost.h"
#include "LanTransIPCore.h"
#import "CoreProviders.h"
@protocol LTIPPacketRouter <NSObject>
- (BOOL)routePacket:(NSData *)packet address:(uint32_t)networkAddress port:(uint16_t)hostPort;
@end
@protocol LTIPTransportRouter <LTIPPacketRouter>
- (int32_t)tick;
- (NSDictionary *)peekOutbound;
- (BOOL)sendOutbound:(NSDictionary *)packet perform:(void (^)(void))send;
- (int32_t)finishOutbound:(NSDictionary *)packet;
@end
@interface LTIPChatLane : NSObject <LTIPPacketRouter>
- (instancetype)initWithProviders:(LT_ICProviders *)providers host:(id<LTIPCoreHost>)host;
- (int32_t)configurePeer:(NSData *)token publicKey:(NSData *)der endpoint:(LT_DEndpoint)endpoint startPacket:(uint32_t)packet;
- (int32_t)sendText:(NSData *)text;
- (int32_t)sendText:(NSData *)text packet:(uint32_t *)packet;
- (int32_t)tick;
// YES means claimed by this path, including a rejected packet: never fall back.
// IP2 is always claimed; v1 receipts only once a trusted context is configured.
- (BOOL)routePacket:(NSData *)packet address:(uint32_t)networkAddress port:(uint16_t)hostPort;
- (NSDictionary *)takeOutboundRecord;
- (BOOL)outboundCurrent:(NSDictionary *)record;
- (NSData *)takeOutbound; // Bounded unsent wire queue; no socket I/O in this lane.
- (LT_ChatStats)stats;
- (void)outputCount:(NSUInteger *)count bytes:(NSUInteger *)bytes;
- (void)stop;
@end
