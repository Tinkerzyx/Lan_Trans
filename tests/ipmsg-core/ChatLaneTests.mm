#import <Cocoa/Cocoa.h>
#import "CoreChatLane.h"
#import "MessageCenter.h"
#include "LanTransIPCore.h"
#include "platform/macos/ChatStore.h"
#include <arpa/inet.h>
#include <filesystem>
#include <memory>
#include <vector>
#include <cstring>
#include <iostream>
static void check(bool ok,const char *message){if(!ok){std::cerr<<"FAIL "<<message<<'\n';std::exit(1);}}
using Bytes=std::vector<uint8_t>;
static const uint8_t *span(const std::string &s){return reinterpret_cast<const uint8_t *>(s.data());}
@interface MessageCenter (LaneProbe)
- (void)processReceiveMessageBuffer:(char *)buffer length:(ssize_t)length from:(struct sockaddr_in)address;
@end
@interface LaneHost : NSObject <LTIPCoreHost>
@property(strong) NSMutableArray<NSString *> *messages;
@property(copy) void (^onAuthenticated)(void);
@property(assign) NSUInteger rejected,limited,delivered;
@end
@implementation LaneHost
- (instancetype)init{self=[super init];if(self)_messages=[NSMutableArray new];return self;}
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)code text:(NSString *)text{(void)text;if([code isEqualToString:@"chat_packet_rejected"])self.rejected++;if([code isEqualToString:@"chat_output_limit"])self.limited++;if([code isEqualToString:@"chat_delivered"])self.delivered++;}
- (void)coreReceivedMessage:(RecvMessage *)message{(void)message;abort();}
- (void)coreAuthenticatedText:(NSString *)text peer:(NSString *)peer{check([peer isEqualToString:[@"LT3-" stringByPaddingToLength:68 withString:@"b" startingAtIndex:0]],"Stable authenticated peer");if(self.onAuthenticated)self.onAuthenticated();[self.messages addObject:text];}
@end
static NSData *wire(LT_Chat *peer,const char *body,uint64_t now){uint32_t id=0;check(!LT_ChatSend(peer,reinterpret_cast<const uint8_t *>(body),static_cast<uint32_t>(strlen(body)),now,&id),"Peer state sends signed/encrypted frame");
 LT_ChatEvent e{};uint32_t n=0;NSData *result=nil;while(!LT_ChatPeek(peer,&e,nullptr,0,&n)){Bytes b(n);check(!LT_ChatPeek(peer,&e,b.data(),n,&n),"Peer event");if(e.kind==LT_CHAT_SEND)result=[NSData dataWithBytes:b.data() length:n];check(!LT_ChatConsume(peer),"Consume peer event");}check(result!=nil,"Peer datagram exists");return result;}
static void inject(MessageCenter *engine,NSData *packet,LT_DEndpoint source){struct sockaddr_in address{};address.sin_family=AF_INET;memcpy(&address.sin_addr,source.address,4);address.sin_port=htons(source.port);NSMutableData *copy=[packet mutableCopy];[copy increaseLengthBy:1];[engine processReceiveMessageBuffer:(char *)copy.mutableBytes length:(ssize_t)packet.length from:address];}
int main(){@autoreleasepool{
 char scratch[]="/tmp/lantrans-chat-lane.XXXXXX";check(mkdtemp(scratch),"Test root");char *resolved=realpath(scratch,nullptr);check(resolved,"Resolve test root");std::string root(resolved);free(resolved);auto path=root+"/store";
 LT_ICProviders *raw=nullptr;const char *reason=nullptr;check(!LT_ICProvidersCreateTest(span(path),static_cast<uint32_t>(path.size()),&raw,&reason),"Isolated existing Store");std::unique_ptr<LT_ICProviders,decltype(&LT_ICProvidersFree)> providers(raw,LT_ICProvidersFree);
 uint32_t n=0;check(LT_ICProvidersPublicKey(raw,nullptr,0,&n)==LT_IC_BUFFER,"Own public size");Bytes ownDer(n);check(!LT_ICProvidersPublicKey(raw,ownDer.data(),n,&n),"Own public copy");LT_CKey *ownRaw=nullptr;check(!LT_MacCryptoKeyImport(ownDer.data(),n,0,&ownRaw),"Own public import");lt_chat::Key ownPublic(ownRaw,LT_MacCryptoKeyFree);
 LT_CKey *peerRaw=nullptr;check(!LT_MacCryptoKeyGenerate(&peerRaw),"Ephemeral peer key");lt_chat::Key peerKey(peerRaw,LT_MacCryptoKeyFree);auto der=lt_chat::exportPublic(peerKey.get());
 const std::string local="LT3-"+std::string(64,'a'),remote="LT3-"+std::string(64,'b'),other="LT3-"+std::string(64,'c');
 LT_DEndpoint a{{127,0,0,11},30001},b{{127,0,0,12},30002};
 LaneHost *host=[LaneHost new];LTIPChatLane *lane=[[LTIPChatLane alloc]initWithProviders:raw host:host];NSData *token=[NSData dataWithBytes:span(remote) length:68],*key=[NSData dataWithBytes:der.data() length:der.size()];
 check([lane configurePeer:token publicKey:key endpoint:b startPacket:100]==LT_IC_NOT_READY,"Unknown peer cannot configure session");auto fingerprint=lt_chat::fingerprint(der);check(!LT_ICProvidersConfirmPeer(raw,span(remote),68,der.data(),static_cast<uint32_t>(der.size()),span(fingerprint),64),"Explicit fixture-only fingerprint confirmation");
 check(![lane configurePeer:token publicKey:key endpoint:b startPacket:100],"Pinned peer configures owned state");check([lane configurePeer:token publicKey:key endpoint:b startPacket:100]==LT_IC_BUSY,"No mutable replacement of active peer");
 LT_Chat *peer=nullptr;check(!LT_ChatCreate(span(remote),68,span(local),68,span("PEER"),4,&a,peerKey.get(),ownPublic.get(),700,0,&peer),"Existing peer Chat state");std::unique_ptr<LT_Chat,decltype(&LT_ChatFree)> owner(peer,LT_ChatFree);
 MessageCenter *engine=[MessageCenter new];engine.lt_chatLane=lane;engine.lt_host=host;
 NSData *first=wire(peer,"hello from pinned peer",0);LT_DEndpoint wrong=b;wrong.port++;
 inject(engine,first,wrong);check(host.messages.count==0 && host.rejected==1 && ![lane takeOutbound],"Original entry rejects wrong source without fallback");
 inject(engine,first,b);check(host.messages.count==1 && [host.messages[0] isEqualToString:@"hello from pinned peer"],"Actual original IP2 receive entry reaches semantic verified message");check([lane takeOutbound]!=nil,"Authenticated receipt queued, never sent here");
 inject(engine,first,b);check(host.messages.count==1 && lane.stats.duplicates==1 && [lane takeOutbound]!=nil,"Replay does not redeliver, receipt repeated");
 NSMutableData *damaged=[first mutableCopy];((uint8_t *)damaged.mutableBytes)[damaged.length/2]^=1;inject(engine,damaged,b);check(host.messages.count==1 && host.rejected==2 && ![lane takeOutbound],"Corrupt cipher produces no message or receipt");
 LT_Chat *impostor=nullptr;check(!LT_ChatCreate(span(other),68,span(local),68,span("PEER"),4,&a,peerKey.get(),ownPublic.get(),900,0,&impostor),"Signed wrong-UID fixture");std::unique_ptr<LT_Chat,decltype(&LT_ChatFree)> impostorOwner(impostor,LT_ChatFree);
 inject(engine,wire(impostor,"must not arrive",0),b);check(host.messages.count==1 && host.rejected==3,"Valid peer signature does not bypass semantic UID check");
 NSData *text=[@"reply" dataUsingEncoding:NSUTF8StringEncoding];check(![lane sendText:text],"Owned state encodes outgoing chat");NSData *outgoing=[lane takeOutbound];check(outgoing!=nil && lane.stats.pending==1,"Outgoing datagram queued and pending tracked");
 check(!LT_ChatReceive(peer,(const uint8_t *)outgoing.bytes,(uint32_t)outgoing.length,&a,1),"Peer state receives actual lane envelope");
 LT_ChatEvent event{};NSData *ack=nil;while(!LT_ChatPeek(peer,&event,nullptr,0,&n)){Bytes bytes(n);check(!LT_ChatPeek(peer,&event,bytes.data(),n,&n),"Peer reply event");if(event.kind==LT_CHAT_SEND)ack=[NSData dataWithBytes:bytes.data() length:n];LT_ChatConsume(peer);}check(ack!=nil,"Peer produces real receipt");
 inject(engine,ack,wrong);check(lane.stats.pending==1,"Receipt endpoint must match");inject(engine,ack,b);check(lane.stats.pending==0 && host.delivered==1,"Original v1 receipt entry reaches same owned state");
 dispatch_apply(64,dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^(size_t i){(void)i;inject(engine,first,b);});check(host.messages.count==1 && lane.stats.duplicates==65,"Concurrent original entry serializes replay state");while([lane takeOutbound]){}
 for(NSUInteger i=0;i<132;i++)inject(engine,first,b);
 check(host.messages.count==1 && host.limited==1 && [lane sendText:text]==LT_IC_NOT_READY && ![lane takeOutbound],"Bounded output closes session instead of accumulating unsent receipts");
 [lane stop];
 lane=[[LTIPChatLane alloc]initWithProviders:raw host:host];engine.lt_chatLane=lane;
 check(![lane configurePeer:token publicKey:key endpoint:b startPacket:200],"Fresh closed-owner replacement uses same Store pin");
 dispatch_semaphore_t entered=dispatch_semaphore_create(0),release=dispatch_semaphore_create(0),received=dispatch_semaphore_create(0),starting=dispatch_semaphore_create(0),stopped=dispatch_semaphore_create(0);
 host.onAuthenticated=^{dispatch_semaphore_signal(entered);dispatch_semaphore_wait(release,DISPATCH_TIME_FOREVER);};
 NSData *next=wire(peer,"in-flight close",2);
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{inject(engine,next,b);dispatch_semaphore_signal(received);});
 check(dispatch_semaphore_wait(entered,dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC))==0,"Authenticated callback entered the state lane");
 LTIPChatLane *closing=lane;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{dispatch_semaphore_signal(starting);[closing stop];dispatch_semaphore_signal(stopped);});
 check(dispatch_semaphore_wait(starting,dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC))==0,"Stop caller entered");
 check(dispatch_semaphore_wait(stopped,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_MSEC))!=0,"Stop waits already admitted state callback");
 dispatch_semaphore_signal(release);
 check(dispatch_semaphore_wait(received,dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC))==0 && dispatch_semaphore_wait(stopped,dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC))==0,"Receive and Stop finish without reverse coreQueue wait");
 host.onAuthenticated=nil;check(host.messages.count==2 && ![lane takeOutbound] && [lane sendText:text]==LT_IC_NOT_READY,"Stop clears queued work and refuses new sends");
 inject(engine,next,b);check(host.messages.count==2,"Stopped context cannot publish a late authenticated body");
 engine.lt_chatLane=nil;engine.lt_host=nil;providers.reset();std::filesystem::remove_all(root);
 std::cout<<"PASS B3B1 lane: pinned owned Chat, original IP2/v1 receipt hooks, endpoint/signature/UID/replay checks, concurrent state, bounded unsent output, Stop before Store; no sockets\n";
}return 0;}
