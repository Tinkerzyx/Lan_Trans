#import "CoreChatLane.h"
@interface LTIPPeerDirectory : NSObject <LTIPTransportRouter>
- (instancetype)initWithProviders:(LT_ICProviders *)providers host:(id<LTIPCoreHost>)host;
- (int32_t)offerPeer:(NSData *)peer key:(NSData *)key endpoint:(LT_DEndpoint)endpoint snapshot:(NSDictionary **)snapshot;
- (int32_t)confirmPeer:(NSData *)peer ticket:(uint64_t)ticket fingerprint:(NSData *)fingerprint;
- (NSArray<NSDictionary *> *)snapshots;
- (int32_t)sendToPeer:(NSData *)peer text:(NSData *)text;
- (int32_t)tick;
- (NSDictionary *)takeOutbound; // packet + peer + address + port, round robin.
- (int32_t)copyPublicKey:(uint8_t *)output capacity:(uint32_t)capacity length:(uint32_t *)length;
- (void)setDisplayName:(NSString *)name;
- (void)stop;
@end
