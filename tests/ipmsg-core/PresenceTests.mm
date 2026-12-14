#import <Cocoa/Cocoa.h>
#import "CorePeerDirectory.h"
#include "CoreTesting.h"
#include "platform/macos/ChatStore.h"
#include "shared/engine/WirePacket.h"
#include <arpa/inet.h>
#include <poll.h>
#include <fcntl.h>
#include <unistd.h>
#include <cassert>
#include <chrono>
#include <filesystem>
#include <string>
#include <vector>
static uint64_t ms(){return uint64_t(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());}
static NSData *packet(uint32_t command,const char *name="peer",uint32_t sequence=700){std::string s="1:"+std::to_string(sequence)+":LT3-"+std::string(64,'b')+":PEER:"+std::to_string(command)+":"+name;s.push_back(0);return [NSData dataWithBytes:s.data() length:s.size()];}
static LT_WirePacket frame(NSData *data){LT_WirePacket f{};assert(!LT_WireParseV1((const uint8_t*)data.bytes,uint32_t(data.length),&f));return f;}
@interface PresenceHost : NSObject <LTIPCoreHost>
@property(assign) uint32_t diagnostics,changes,expiredReasons;
@end
@implementation PresenceHost
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)code text:(NSString *)text{(void)text;if([code isEqual:@"file_context_presence_expired"])self.expiredReasons++;if([code isEqual:@"presence_changed"])self.changes++;else self.diagnostics++;}
- (void)coreReceivedMessage:(RecvMessage *)message{(void)message;abort();}
@end
@interface LTIPPeerDirectory (QueueProbe)
- (id)inboxLane:(NSData *)peer;
- (BOOL)queueControl:(uint32_t)command body:(NSString *)body peer:(NSData *)peer endpoint:(LT_DEndpoint)endpoint;
@end
@interface TimedDirectory : LTIPPeerDirectory
@property(assign) uint64_t time;
@end
@implementation TimedDirectory
- (uint64_t)clock{return self.time;}
@end
static void clear(LTIPPeerDirectory *d){while([d takeOutbound]){}}
static NSDictionary *presenceLease(LTIPPeerDirectory *d){
 for(unsigned i=0;i<64;i++){NSDictionary *wire=[d peekOutbound];assert(wire);uint32_t mode=frame(wire[@"packet"]).command&255;
  if(mode>=1&&mode<=4)return wire;assert(![d finishOutbound:wire]);}assert(false);return nil;
}
static NSDictionary *contact(LTIPPeerDirectory *d){NSArray *rows=[d presenceSnapshots];assert(rows.count==1);return rows[0];}
struct UDP {
 int fd;uint16_t port;
 UDP(){fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);sockaddr_in a{};a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(INADDR_LOOPBACK);assert(!bind(fd,(sockaddr*)&a,sizeof(a)));socklen_t n=sizeof(a);assert(!getsockname(fd,(sockaddr*)&a,&n));port=ntohs(a.sin_port);}
 ~UDP(){close(fd);}
 void send(NSData *data,uint16_t target){sockaddr_in a{};a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(INADDR_LOOPBACK);a.sin_port=htons(target);assert(sendto(fd,data.bytes,data.length,0,(sockaddr*)&a,sizeof(a))==(ssize_t)data.length);}
 NSData *receive(uint16_t sourcePort,uint32_t mode){uint64_t end=ms()+3000;while(ms()<end){pollfd p{fd,POLLIN,0};int ready=poll(&p,1,100);if(ready<=0)continue;uint8_t b[4096];sockaddr_in a{};socklen_t n=sizeof(a);ssize_t used=recvfrom(fd,b,sizeof(b),0,(sockaddr*)&a,&n);assert(used>0&&ntohs(a.sin_port)==sourcePort);NSData *data=[NSData dataWithBytes:b length:used];if((frame(data).command&255)==mode)return data;}assert(false);return nil;}
};
int main(){@autoreleasepool {
 static_assert(sizeof(LT_ICPresence)==616,"presence ABI");static_assert(offsetof(LT_ICPresence,peer)==36,"presence peer offset");static_assert(sizeof(LT_ICReceiveStats)==24,"receive ABI");
 char temp[]="/tmp/lantrans-presence.XXXXXX";assert(mkdtemp(temp));char *canonical=realpath(temp,nullptr);assert(canonical);std::string root(canonical);free(canonical);std::string path=root+"/directory";
 LT_ICProviders *providers=nullptr;const char *reason=nullptr;assert(!LT_ICProvidersCreateTest((const uint8_t*)path.data(),uint32_t(path.size()),&providers,&reason));
 // Deterministic same-production-state capability expiry, with no EXIT packet.
 std::string capPath=root+"/capabilities";LT_ICProviders *capProviders=nullptr;
 assert(!LT_ICProvidersCreateTest((const uint8_t*)capPath.data(),uint32_t(capPath.size()),&capProviders,&reason));
 PresenceHost *capHost=[PresenceHost new];TimedDirectory *capDirectory=[[TimedDirectory alloc]initWithProviders:capProviders host:capHost];capDirectory.time=1;
 uint32_t capIP=htonl(INADDR_LOOPBACK);
 NSArray *capTargets=@[@{@"address":[NSData dataWithBytes:&capIP length:4],@"port":@43999}];
 // Visibility is independent of receiving contacts and invalidates a leased
 // online announcement, including replies queued by a new peer ENTRY.
 std::string visPath=root+"/visibility";LT_ICProviders *visProviders=nullptr;
 assert(!LT_ICProvidersCreateTest((const uint8_t*)visPath.data(),uint32_t(visPath.size()),&visProviders,&reason));
 PresenceHost *visHost=[PresenceHost new];TimedDirectory *vis=[[TimedDirectory alloc]initWithProviders:visProviders host:visHost];vis.time=1;
 assert(![vis startAnnouncements:capTargets refreshInterfaces:NO]);
 NSDictionary *leasedOnline=[vis peekOutbound];assert(leasedOnline&&(frame(leasedOnline[@"packet"]).command&255)==1);
 assert(![vis setVisible:NO]);__block BOOL leaked=NO;
 assert(![vis sendOutbound:leasedOnline perform:^{leaked=YES;}]);assert(!leaked);
 NSDictionary *visibilityExit=[vis takeOutbound];assert(visibilityExit&&(frame(visibilityExit[@"packet"]).command&255)==2);
 assert([vis routePacket:packet(0x03c00001) address:capIP port:43999]);
 assert([vis presenceSnapshots].count==1&&[[vis presenceSnapshots][0][@"online"]boolValue]);
 assert(![vis refreshContacts]); // Manual refresh must not reveal hidden identity.
 [vis setDisplayName:@"hidden profile"];assert(![vis setAway:YES]);vis.time=20001;assert(![vis tick]);
 for(unsigned i=0;i<128;i++){NSDictionary *wire=[vis takeOutbound];if(!wire)break;uint32_t mode=frame(wire[@"packet"]).command&255;assert(mode!=1&&mode!=3&&mode!=4);}
 assert(![vis setVisible:YES]);NSDictionary *resumed=[vis takeOutbound];assert(resumed&&(frame(resumed[@"packet"]).command&255)==1);
 [vis stop];LT_ICProvidersFree(visProviders);
 puts("PASS hidden EXIT, stale leased presence refusal, no online replies/ticks, passive contact receive and online restoration");
 assert(![capDirectory startAnnouncements:capTargets refreshInterfaces:NO]);
 NSDictionary *beforeReady=[capDirectory peekOutbound];assert(beforeReady&&!(frame(beforeReady[@"packet"]).command&0x00240000));
 NSData *capPeer=[[@"LT3-" stringByAppendingString:[@"" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0]]dataUsingEncoding:NSASCIIStringEncoding];
 LT_CKey *rawCapKey=nullptr;assert(!LT_MacCryptoKeyGenerate(&rawCapKey));lt_chat::Key capKey(rawCapKey,LT_MacCryptoKeyFree);
 std::string capAnswer=lt_chat::publicAnswer(capKey.get(),0x41d00004);
 assert([capDirectory routePacket:packet(0x03e40001) address:capIP port:43999]);
 assert([capDirectory routePacket:packet(0x73,capAnswer.c_str()) address:capIP port:43999]);
 NSArray *capRows=[capDirectory snapshots];assert(capRows.count==1);NSDictionary *capOffer=capRows[0];
 assert(![capDirectory confirmPeer:capPeer ticket:[capOffer[@"ticket"]unsignedLongLongValue] fingerprint:capOffer[@"fingerprint"]]);
 NSDictionary *onlineCaps=[capDirectory fileCapabilities:capPeer];assert([onlineCaps[@"flags"]unsignedIntValue]==31);
 uint64_t capTicket=[onlineCaps[@"ticket"]unsignedLongLongValue],onlineRevision=[onlineCaps[@"revision"]unsignedLongLongValue];
 UDP capUDP;int capTCP=socket(AF_INET,SOCK_STREAM,0);assert(capTCP>=0);sockaddr_in capBind{};capBind.sin_family=AF_INET;capBind.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
 assert(!bind(capTCP,(sockaddr*)&capBind,sizeof(capBind))&&!listen(capTCP,1));
 assert(!fcntl(capTCP,F_SETFL,fcntl(capTCP,F_GETFL,0)|O_NONBLOCK));
 // Same directory/runtime: two receive-only lanes and outgoing lane coexist.
 LTIPPeerDirectory *savedDirectory=capDirectory;
 capDirectory=[[TimedDirectory alloc]initWithProviders:capProviders host:capHost];capDirectory.time=1;
 assert(![capDirectory startAnnouncements:capTargets refreshInterfaces:NO]);
 assert([capDirectory routePacket:packet(0x03e40001) address:capIP port:43999]);
 assert([capDirectory routePacket:packet(0x73,capAnswer.c_str()) address:capIP port:43999]);
 NSDictionary *budgetOffer=[capDirectory snapshots][0];assert(![capDirectory confirmPeer:capPeer ticket:[budgetOffer[@"ticket"]unsignedLongLongValue] fingerprint:budgetOffer[@"fingerprint"]]);
 uint64_t savedTicket=capTicket,savedRevision=onlineRevision;capTicket=[budgetOffer[@"ticket"]unsignedLongLongValue];onlineRevision=[[capDirectory fileCapabilities:capPeer][@"revision"]unsignedLongLongValue];clear(capDirectory);
 assert(![capDirectory startInboxUDP:capUDP.fd generation:1]);clear(capDirectory);
 assert([capDirectory inboxLane:capPeer]);
 NSData *secondPeer=[[@"LT3-" stringByAppendingString:[@"" stringByPaddingToLength:64 withString:@"c" startingAtIndex:0]]dataUsingEncoding:NSASCIIStringEncoding];
 auto secondPacket=[&](uint32_t command,const char *body){NSData *original=packet(command,body);NSMutableData *copy=[original mutableCopy];std::string token="LT3-"+std::string(64,'b');const char *at=(const char*)memmem(copy.bytes,copy.length,token.data(),token.size());assert(at);memcpy((char*)copy.mutableBytes+(at-(const char*)copy.bytes),secondPeer.bytes,68);return copy;};
 assert([capDirectory routePacket:secondPacket(0x03e40001,"second") address:capIP port:43998]);
 assert([capDirectory routePacket:secondPacket(0x73,capAnswer.c_str()) address:capIP port:43998]);
 NSDictionary *secondOffer=[capDirectory snapshots][1];assert(![capDirectory confirmPeer:secondPeer ticket:[secondOffer[@"ticket"]unsignedLongLongValue] fingerprint:secondOffer[@"fingerprint"]]);
 clear(capDirectory);assert([capDirectory inboxLane:secondPeer]);
 assert(![capDirectory enableFilesChecked:capPeer ticket:capTicket revision:onlineRevision udp:capUDP.fd listener:capTCP generation:1]);clear(capDirectory);
 assert([capDirectory inboxContext:capPeer]&&[capDirectory inboxContext:secondPeer]);
 [capDirectory stopFiles];clear(capDirectory);
 assert(![capDirectory enableFilesChecked:secondPeer ticket:[secondOffer[@"ticket"]unsignedLongLongValue] revision:[[capDirectory fileCapabilities:secondPeer][@"revision"]unsignedLongLongValue] udp:capUDP.fd listener:capTCP generation:1]);clear(capDirectory);
 [capDirectory stopInbox];clear(capDirectory);assert(![capDirectory inboxContext:capPeer]);
 assert(![capDirectory startInboxUDP:capUDP.fd generation:1]);clear(capDirectory);
 assert([capDirectory inboxLane:capPeer]&&[capDirectory inboxLane:secondPeer]);
 // Inject IPv4 source migration through the production routing entry. No
 // secondary loopback alias is configured and no packet is sent to 127.0.0.2.
 NSDictionary *oldInbox=[capDirectory inboxContext:capPeer];assert(oldInbox);
 uint64_t oldContext=[oldInbox[@"context"]unsignedLongLongValue];
 const uint32_t movedIP=htonl(0x7f000002);
 assert([capDirectory routePacket:packet(0x03e40001,"renamed same device") address:movedIP port:43999]);
 assert(![capDirectory inboxContext:capPeer]);
 assert([capDirectory inboxCommand:4 transfer:1 path:[NSData data] peer:capPeer context:oldContext ticket:[oldInbox[@"ticket"]unsignedLongLongValue] revision:[oldInbox[@"revision"]unsignedLongLongValue]]==LT_IC_NOT_READY);
 assert([capDirectory routePacket:packet(0x73,capAnswer.c_str()) address:capIP port:43999]);
 assert(![capDirectory inboxContext:capPeer]); // Old source must not reactivate.
 assert([capDirectory routePacket:packet(0x73,capAnswer.c_str()) address:movedIP port:43999]);
 NSDictionary *movedOffer=nil;for(NSDictionary *r in [capDirectory snapshots])if([r[@"peer"]isEqual:capPeer])movedOffer=r;
 assert(movedOffer&&[movedOffer[@"known"]unsignedIntValue]==1&&[movedOffer[@"ticket"]unsignedLongLongValue]!=capTicket);
 assert(![capDirectory confirmPeer:capPeer ticket:[movedOffer[@"ticket"]unsignedLongLongValue] fingerprint:movedOffer[@"fingerprint"]]);clear(capDirectory);
 assert([capDirectory inboxLane:capPeer]);assert([[capDirectory inboxContext:capPeer][@"context"]unsignedLongLongValue]!=oldContext);
 puts("PASS injected IPv4 migration revokes old context/ticket, rejects old source, preserves same-key pin and prepares new context; no name-based trust");
 [capDirectory stopFiles];[capDirectory stopInbox];clear(capDirectory);
 // Remove second synthetic contact so original queue-pressure assertions below
 // retain their two-announcement transition fixture.
 assert([capDirectory routePacket:secondPacket(2,"") address:capIP port:43998]);clear(capDirectory);
 puts("PASS same runtime two inbox + outgoing reservation, receive-first/send-first, outgoing reprepare and inbox Stop release; no restart");
 [capDirectory stop];capDirectory=(TimedDirectory *)savedDirectory;capTicket=savedTicket;onlineRevision=savedRevision;
 // Fill all 64 slots with non-presence replies, plus a leased reply.
 clear(capDirectory);[capDirectory finishOutbound:beforeReady];
 LT_DEndpoint pressureTarget{};memcpy(pressureTarget.address,&capIP,4);pressureTarget.port=43999;
 for(unsigned i=0;i<63;i++)assert([capDirectory queueControl:0x73 body:@"fixture" peer:[NSData data] endpoint:pressureTarget]);
 assert([capDirectory enableFilesChecked:capPeer ticket:capTicket revision:onlineRevision udp:capUDP.fd listener:capTCP generation:1]==LT_IC_LIMIT); // only one free slot, full transition needs two
 assert(![capDirectory fileContext:capPeer]);
 assert([capDirectory queueControl:0x73 body:@"fixture" peer:[NSData data] endpoint:pressureTarget]);
 NSDictionary *pressureLease=[capDirectory peekOutbound];assert(pressureLease);
 assert([capDirectory enableFilesChecked:capPeer ticket:capTicket revision:onlineRevision udp:capUDP.fd listener:capTCP generation:1]==LT_IC_LIMIT);
 assert(![capDirectory fileContext:capPeer]);
 clear(capDirectory);
 assert([capDirectory enableFilesChecked:capPeer ticket:capTicket revision:onlineRevision udp:capUDP.fd listener:capTCP generation:1]==LT_IC_LIMIT); // lease still owns capacity
 assert(![capDirectory finishOutbound:pressureLease]);
 int32_t contextResult=[capDirectory enableFilesChecked:capPeer ticket:capTicket revision:onlineRevision udp:capUDP.fd listener:capTCP generation:1];assert(!contextResult);
 NSDictionary *onlineContext=[capDirectory fileContext:capPeer];assert([onlineContext[@"context"]unsignedLongLongValue]);
 __block BOOL stalePresenceSent=NO;assert(![capDirectory sendOutbound:beforeReady perform:^{stalePresenceSent=YES;}]);assert(!stalePresenceSent);
 NSDictionary *readyPresence=presenceLease(capDirectory);assert((frame(readyPresence[@"packet"]).command&0x002400ff)==0x00240001);
 clear(capDirectory);assert(![capDirectory finishOutbound:readyPresence]);
 capDirectory.time=1001;assert([capDirectory routePacket:packet(0x03e40001,"peer",801) address:capIP port:43999]);
 NSDictionary *readyAnswer=presenceLease(capDirectory);assert((frame(readyAnswer[@"packet"]).command&0x002400ff)==0x00240003);
 assert(![capDirectory finishOutbound:readyAnswer]);clear(capDirectory);NSString *capSource=[NSString stringWithUTF8String:(root+"/cap-source.bin").c_str()];assert([[@"fixture" dataUsingEncoding:NSUTF8StringEncoding]writeToFile:capSource atomically:YES]);
 assert(![capDirectory fileCommandChecked:1 transfer:7 path:[capSource dataUsingEncoding:NSUTF8StringEncoding] peer:capPeer ticket:capTicket revision:onlineRevision context:[onlineContext[@"context"]unsignedLongLongValue]]);
 NSDictionary *fileLease=nil;auto leaseDeadline=ms()+3000;while(ms()<leaseDeadline){assert(![capDirectory tick]);fileLease=[capDirectory peekOutbound];if([fileLease[@"file"]boolValue])break;if(fileLease)[capDirectory finishOutbound:fileLease];usleep(1000);}assert([fileLease[@"file"]boolValue]);
 // Windows HostStatus announcements omit packet UTF8OPT; ANSENTRY to a
 // CAPUTF8 peer adds it (mainwinmsg.cpp). Same endpoint/key/file capability.
 for(unsigned i=0;i<24;i++){
  uint32_t command=(i%2?0x03e40003:0x03640001);
  assert([capDirectory routePacket:packet(command,"peer",701+i) address:capIP port:43999]);
  NSDictionary *stableCaps=[capDirectory fileCapabilities:capPeer];
  assert([stableCaps[@"revision"]unsignedLongLongValue]==onlineRevision);
  assert([[capDirectory fileContext:capPeer][@"context"]unsignedLongLongValue]==[onlineContext[@"context"]unsignedLongLongValue]);
 }
 __block BOOL stableWireSent=NO;assert([capDirectory sendOutbound:fileLease perform:^{stableWireSent=YES;}]);assert(stableWireSent);
 capDirectory.time=46000;assert(![capDirectory tick]);NSDictionary *beforeTimeout=[capDirectory fileCapabilities:capPeer];
 assert([beforeTimeout[@"flags"]unsignedIntValue]==31&&[beforeTimeout[@"revision"]unsignedLongLongValue]==onlineRevision);
 capDirectory.time=46001;assert(![capDirectory tick]);NSDictionary *offlineCaps=[capDirectory fileCapabilities:capPeer];
 assert(capHost.expiredReasons==1);
 __block BOOL oldWireSent=NO;assert(![capDirectory sendOutbound:fileLease perform:^{oldWireSent=YES;}]);assert(!oldWireSent);
 assert(![capDirectory fileContext:capPeer]);assert([capDirectory fileCommandChecked:3 transfer:1 path:[NSData data] peer:capPeer ticket:capTicket revision:onlineRevision context:[onlineContext[@"context"]unsignedLongLongValue]]==LT_IC_NOT_READY);
 uint64_t offlineRevision=[offlineCaps[@"revision"]unsignedLongLongValue];
 assert(!([offlineCaps[@"flags"]unsignedIntValue]&2)&&offlineRevision>onlineRevision&&[offlineCaps[@"ticket"]unsignedLongLongValue]==capTicket&&[offlineCaps[@"crypto"]unsignedIntValue]==0x41d00004);
 assert([offlineCaps[@"options"]isEqual:onlineCaps[@"options"]]);
 capDirectory.time=46002;assert(![capDirectory tick]);assert(capHost.expiredReasons==1);assert([[capDirectory fileCapabilities:capPeer][@"revision"]unsignedLongLongValue]==offlineRevision);
 assert([[capDirectory fileCapabilities:capPeer][@"revision"]unsignedLongLongValue]==offlineRevision); // Reads never manufacture a revision.
 capDirectory.time=46003;assert([capDirectory routePacket:packet(0x03e40001) address:capIP port:43999]);
 NSDictionary *restoredCaps=[capDirectory fileCapabilities:capPeer];
 assert([restoredCaps[@"flags"]unsignedIntValue]==31&&[restoredCaps[@"revision"]unsignedLongLongValue]>offlineRevision&&[restoredCaps[@"ticket"]unsignedLongLongValue]==capTicket&&[restoredCaps[@"crypto"]unsignedIntValue]==0x41d00004);
 // Real CAPFILEENC capability downgrade still invalidates checked context.
 assert(![capDirectory enableFilesChecked:capPeer ticket:capTicket revision:[restoredCaps[@"revision"]unsignedLongLongValue] udp:capUDP.fd listener:capTCP generation:1]);
 assert([capDirectory fileContext:capPeer]);clear(capDirectory);
 assert(![capDirectory setAway:YES]);NSDictionary *queuedReady=presenceLease(capDirectory);
 assert((frame(queuedReady[@"packet"]).command&0x002401ff)==0x00240104);
 assert([capDirectory routePacket:packet(0x03e00001,"peer",800) address:capIP port:43999]);
 assert(![capDirectory fileContext:capPeer]);
 assert(![capDirectory sendOutbound:queuedReady perform:^{stalePresenceSent=YES;}]);assert(!stalePresenceSent);
 assert([[capDirectory fileCapabilities:capPeer][@"revision"]unsignedLongLongValue]>[restoredCaps[@"revision"]unsignedLongLongValue]);
 // The ready presence lease and queued presence must not survive teardown.
 NSDictionary *withdrawn=presenceLease(capDirectory);assert(withdrawn&&!(frame(withdrawn[@"packet"]).command&0x00240000));[capDirectory finishOutbound:withdrawn];
 close(capTCP);
 [capDirectory stop];LT_ICProvidersFree(capProviders);
 puts("PASS encoding-only UTF8 alternation preserves active context; real file capability downgrade revokes; natural45s offline advances bound capability revision once, stable reads/ticks and new revision on ENTRY; deterministic clock, no EXIT or sleep");
 PresenceHost *host=[PresenceHost new];TimedDirectory *d=[[TimedDirectory alloc]initWithProviders:providers host:host];
 uint32_t ip=htonl(INADDR_LOOPBACK);NSArray *targets=@[@{@"address":[NSData dataWithBytes:&ip length:4],@"port":@43000}];[d setDisplayName:@"C3 名字"];
 assert(![d startAnnouncements:targets refreshInterfaces:NO]);NSDictionary *entry=[d takeOutbound];assert((frame(entry[@"packet"]).command&255)==1&&[entry[@"owner"][@"port"]unsignedIntValue]==43000);clear(d);
 d.time=9999;assert(![d tick]&&![d takeOutbound]);d.time=10000;assert(![d tick]);entry=[d takeOutbound];assert((frame(entry[@"packet"]).command&255)==1);clear(d);
 assert([d routePacket:packet(0x03c00001) address:ip port:43001]);assert([contact(d)[@"online"]boolValue]&&![contact(d)[@"configured"]boolValue]&&[d snapshots].count==0);clear(d);
 // Bounded diagnostics plus per-IP160 and global200 packet admission.
 NSData *bad=[@"malformed" dataUsingEncoding:NSUTF8StringEncoding];for(unsigned i=0;i<200;i++)assert([d routePacket:bad address:ip port:43001]);
 for(unsigned i=0;i<80;i++){uint32_t other=htonl(0x7f000002+i);assert([d routePacket:bad address:other port:43002]);}
 uint64_t admitted=0,dropped=0;[d receiveAdmitted:&admitted dropped:&dropped];assert(admitted==200&&dropped==81&&host.diagnostics<=8);assert([contact(d)[@"online"]boolValue]);
 d.time=11000;for(unsigned i=0;i<65;i++)assert([d routePacket:bad address:htonl(0x0a000001+i) port:44000]);[d receiveAdmitted:&admitted dropped:&dropped];assert(admitted==264&&dropped==82);
 d.time=12000;assert([d routePacket:packet(0x03c00002) address:ip port:43002]);assert([contact(d)[@"online"]boolValue]);
 d.time=13000;assert([d routePacket:packet(0x03c00104,"away") address:ip port:43001]);assert(([contact(d)[@"options"]unsignedIntValue]&0x100)&&[contact(d)[@"online"]boolValue]);clear(d);
 d.time=14000;assert([d routePacket:packet(0x03c00002) address:ip port:43001]);assert(![contact(d)[@"online"]boolValue]);
 d.time=15000;assert([d routePacket:packet(0x03c00003,"back") address:ip port:43001]);assert([contact(d)[@"online"]boolValue]&&!([contact(d)[@"options"]unsignedIntValue]&0x100));clear(d);
 d.time=59999;assert(![d tick]&&[contact(d)[@"online"]boolValue]);clear(d);d.time=60000;assert(![d tick]&&![contact(d)[@"online"]boolValue]);clear(d);
 assert(![d setAway:YES]);entry=[d takeOutbound];assert((frame(entry[@"packet"]).command&0x100)&&(frame(entry[@"packet"]).command&255)==4);clear(d);
 for(unsigned i=0;i<100;i++)[d setDisplayName:@"changed profile"];
 NSArray *exit=[d goodbyePackets];assert(exit.count==2);for(NSDictionary *record in exit)assert((frame(record[@"packet"]).command&255)==2);assert([d goodbyePackets].count==0);[d stop];
 TimedDirectory *crowded=[[TimedDirectory alloc]initWithProviders:providers host:host];
 for(unsigned i=0;i<33;i++){
  char suffix[3];snprintf(suffix,sizeof(suffix),"%02x",i);std::string id="LT3-"+std::string(62,'c')+suffix;
  std::string raw="1:100:"+id+":PEER:62914561:capacity";raw.push_back(0);
  assert([crowded routePacket:[NSData dataWithBytes:raw.data() length:raw.size()] address:ip port:uint16_t(46000+i)]);
 }
 NSArray *all=[crowded presenceSnapshots];assert(all.count==33&&[all.lastObject[@"online"]boolValue]&&[crowded snapshots].count==0);
 crowded.time=40000;std::string update="1:101:LT3-"+std::string(62,'c')+"20:PEER:62914820:changed";update.push_back(0);
 assert([crowded routePacket:[NSData dataWithBytes:update.data() length:update.size()] address:ip port:46032]);
 all=[crowded presenceSnapshots];assert(all.count==33&&[all.lastObject[@"name"]isEqual:[@"changed" dataUsingEncoding:NSUTF8StringEncoding]]&&[all.lastObject[@"seen"]unsignedLongLongValue]==40000&&([all.lastObject[@"options"]unsignedIntValue]&0x100));
 clear(crowded);std::string keyRequest="1:102:LT3-"+std::string(62,'c')+"20:PEER:114:40500004";keyRequest.push_back(0);
 assert([crowded routePacket:[NSData dataWithBytes:keyRequest.data() length:keyRequest.size()] address:ip port:46032]);assert(![crowded takeOutbound]&&[crowded snapshots].count==0);
 crowded.time=45000;assert(![crowded tick]);all=[crowded presenceSnapshots];assert([all.lastObject[@"online"]boolValue]);
 [crowded stop];LT_ICProvidersFree(providers);
 // Untargeted discovery control has no peer identity; test output must zero it.
 LT_IPCore *offline=nullptr;assert(!LT_ICCreate(&offline));path=root+"/output";assert(!LT_ICTestPrepare(offline,(const uint8_t*)path.data(),uint32_t(path.size())));NSData *discovery=packet(0x03c00001);const uint8_t loopback[4]={127,0,0,1};assert(!LT_ICTestDatagram(offline,(const uint8_t*)discovery.bytes,uint32_t(discovery.length),loopback,4,45001));
 LT_ICPeerOffer outputOwner{};std::vector<uint8_t> output(60000);uint32_t used=0;assert(!LT_ICTestOutput(offline,&outputOwner,output.data(),60000,&used));uint8_t zeroPeer[68]={};assert(!memcmp(outputOwner.peer,zeroPeer,68)&&outputOwner.port==45001);LT_ICFree(offline);
 // Public lifecycle through original worker/pump, real bounded loopback ENTRY/EXIT.
 UDP peer;LT_IPCore *core=nullptr;assert(!LT_ICCreate(&core));path=root+"/facade";assert(!LT_ICTestPrepare(core,(const uint8_t*)path.data(),uint32_t(path.size())));
 const uint8_t name[]="C3 public";assert(!LT_ICSetProfile(core,name,sizeof(name)-1)&&!LT_ICSetAway(core,1)&&!LT_ICTestAnnouncementTarget(core,peer.port)&&!LT_ICTestEnableStart(core,0,0)&&!LT_ICStart(core));LT_ICState running{};assert(!LT_ICGetState(core,&running));NSData *actual=peer.receive(running.bound_port,1);assert(frame(actual).command&0x100);
 peer.send(packet(0x03c00001),running.bound_port);uint64_t end=ms()+3000;uint32_t count=0;while(ms()<end){assert(!LT_ICPresenceCount(core,&count));if(count)break;usleep(1000);}assert(count==1);LT_ICPresence row{};assert(!LT_ICPresenceAt(core,0,&row)&&row.struct_size==616&&(row.flags&1)&&!(row.flags&4)&&row.port==peer.port&&row.name_length==4);
 peer.send(packet(0x03c00104,"away"),running.bound_port);end=ms()+3000;while(ms()<end){assert(!LT_ICPresenceAt(core,0,&row));if(row.flags&2)break;usleep(1000);}assert((row.flags&3)==3);
 peer.send(packet(0x03c00002),running.bound_port);end=ms()+3000;while(ms()<end){assert(!LT_ICPresenceAt(core,0,&row));if(!(row.flags&1))break;usleep(1000);}assert(!(row.flags&1));
 peer.send(packet(0x03c00001,""),running.bound_port);end=ms()+3000;while(ms()<end){assert(!LT_ICPresenceAt(core,0,&row));if(!row.name_length&&(row.flags&1))break;usleep(1000);}assert(!row.name_length&&(row.flags&1));
 assert(!LT_ICSetAway(core,0));actual=peer.receive(running.bound_port,4);assert(!(frame(actual).command&0x100));
 LT_ICReceiveStats traffic{};assert(!LT_ICGetReceiveStats(core,&traffic)&&traffic.admitted>=3&&!traffic.dropped);assert(!LT_ICStop(core));actual=peer.receive(running.bound_port,2);assert((frame(actual).command&255)==2);memset(&row,0x5a,sizeof(row));assert(LT_ICPresenceAt(core,0,&row)==LT_IC_NOT_READY&&!row.struct_size);LT_ICFree(core);
 std::filesystem::remove_all(root);puts("PASS C3 presence: shared10s/45s discovery, source-bound EXIT, NOTIFY/away/profile, untrusted presence, bounded200/global160/source admission/diagnostics, recovery, actual original UDP ENTRY and quiesced EXIT; loopback only");
}return 0;}
