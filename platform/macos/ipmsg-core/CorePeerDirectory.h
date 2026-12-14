#import "CoreChatLane.h"
@interface LTIPPeerDirectory : NSObject <LTIPTransportRouter>
- (instancetype)initWithProviders:(LT_ICProviders *)providers host:(id<LTIPCoreHost>)host;
- (int32_t)offerPeer:(NSData *)peer key:(NSData *)key endpoint:(LT_DEndpoint)endpoint snapshot:(NSDictionary **)snapshot;
- (int32_t)confirmPeer:(NSData *)peer ticket:(uint64_t)ticket fingerprint:(NSData *)fingerprint;
- (NSArray<NSDictionary *> *)snapshots;
- (NSDictionary *)fileCapabilities:(NSData *)peer;
- (int32_t)sendToPeer:(NSData *)peer text:(NSData *)text packet:(uint32_t *)packet;
- (int32_t)sendToPeer:(NSData *)peer text:(NSData *)text;
- (int32_t)tick;
- (NSDictionary *)takeOutbound; // packet + peer + address + port, round robin.
- (int32_t)copyPublicKey:(uint8_t *)output capacity:(uint32_t)capacity length:(uint32_t *)length;
- (int32_t)setAway:(BOOL)away;
- (int32_t)refreshContacts;
- (int32_t)setVisible:(BOOL)visible;
- (void)setDisplayName:(NSString *)name;
// Lifecycle only; broadcast endpoints copied, at most16. Test callers use loopback.
- (int32_t)startAnnouncements:(NSArray<NSDictionary *> *)targets refreshInterfaces:(BOOL)refresh;
- (NSArray<NSDictionary *> *)goodbyePackets;
- (NSArray<NSDictionary *> *)presenceSnapshots;
- (void)receiveAdmitted:(uint64_t *)admitted dropped:(uint64_t *)dropped;
- (uint64_t)clock; // Monotonic production clock; deterministic subclasses only in tests.
- (int32_t)enableFiles:(NSData *)peer udp:(int)udp listener:(int)listener generation:(uint64_t)generation;
- (int32_t)fileCommand:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path;
- (int32_t)enableFilesChecked:(NSData *)peer ticket:(uint64_t)ticket revision:(uint64_t)revision udp:(int)udp listener:(int)listener generation:(uint64_t)generation;
- (NSDictionary *)fileContext:(NSData *)peer;
- (int32_t)fileCommandChecked:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path peer:(NSData *)peer ticket:(uint64_t)ticket revision:(uint64_t)revision context:(uint64_t)context;
- (int32_t)startInboxUDP:(int)udp generation:(uint64_t)generation;
- (NSDictionary *)inboxContext:(NSData *)peer;
- (int32_t)inboxCommand:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path peer:(NSData *)peer context:(uint64_t)context ticket:(uint64_t)ticket revision:(uint64_t)revision;
- (void)stopInbox;
- (void)stopFiles;
- (void)stop;
@end
