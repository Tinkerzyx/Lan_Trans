#import <Cocoa/Cocoa.h>
#import "CorePeerDirectory.h"
#import "CoreRuntime.h"
#import "CoreListener.h"
#include <fcntl.h>
#import "MessageCenter.h"
#include "CoreTesting.h"
#include "platform/macos/ChatStore.h"
#include "shared/engine/WirePacket.h"
#include "shared/engine/IPDict.h"
#include <fstream>
#include <sstream>
#include <arpa/inet.h>
#include <sys/socket.h>
#include <poll.h>
#include <unistd.h>
#include <errno.h>
#include <chrono>
#include <algorithm>
#include <filesystem>
#include <functional>
#include <memory>
#include <vector>
#include <string>
#include <cstring>
#include <cstdlib>
#include <iostream>
using Bytes=std::vector<uint8_t>;
static void check(bool ok,const char *why){if(!ok){std::cerr<<"FAIL "<<why<<'\n';std::exit(1);}}
static const uint8_t *span(const std::string &s){return reinterpret_cast<const uint8_t *>(s.data());}
static uint64_t clockMs(){return uint64_t(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());}
struct UDP {int fd=-1;uint16_t port=0;std::vector<Bytes> observed;
 UDP(){fd=socket(AF_INET,SOCK_DGRAM,0);check(fd>=0,"Fixture UDP socket");int size=262144;check(!setsockopt(fd,SOL_SOCKET,SO_RCVBUF,&size,sizeof(size))&&!setsockopt(fd,SOL_SOCKET,SO_SNDBUF,&size,sizeof(size)),"Fixture socket capacity");sockaddr_in address{};address.sin_family=AF_INET;address.sin_addr.s_addr=htonl(INADDR_LOOPBACK);check(!bind(fd,(sockaddr *)&address,sizeof(address)),"Fixture loopback bind");socklen_t n=sizeof(address);check(!getsockname(fd,(sockaddr *)&address,&n),"Fixture port");port=ntohs(address.sin_port);}
 ~UDP(){if(fd>=0)close(fd);}UDP(const UDP&)=delete;
 void send(const Bytes &b,uint16_t target){sockaddr_in to{};to.sin_family=AF_INET;to.sin_addr.s_addr=htonl(INADDR_LOOPBACK);to.sin_port=htons(target);check(sendto(fd,b.data(),b.size(),0,(sockaddr *)&to,sizeof(to))==(ssize_t)b.size(),"Fixture datagram send");}
 Bytes receive(uint16_t sourcePort,const std::function<bool(const Bytes &)> &match){auto end=clockMs()+5000;while(clockMs()<end){pollfd p{fd,POLLIN,0};int timeout=int(std::max<int64_t>(1,int64_t(end)-int64_t(clockMs())));int result=poll(&p,1,timeout);if(result<0&&errno==EINTR)continue;check(result>0,"Loopback datagram deadline");Bytes b(65536);sockaddr_in source{};socklen_t n=sizeof(source);ssize_t used=recvfrom(fd,b.data(),b.size(),MSG_DONTWAIT,(sockaddr *)&source,&n);if(used<0&&(errno==EAGAIN||errno==EINTR))continue;check(used>0&&ntohs(source.sin_port)==sourcePort&&source.sin_addr.s_addr==htonl(INADDR_LOOPBACK),"Actual source endpoint");b.resize(size_t(used));observed.push_back(b);if(match(b))return b;}check(false,"Receive timeout");return {};}
};
static Bytes v1(const std::string &peer,uint32_t command,const std::string &body){auto s="1:700:"+peer+":PEER:"+std::to_string(command)+":"+body;Bytes b(s.begin(),s.end());b.push_back(0);return b;}
static bool mode(const Bytes &b,uint32_t want){LT_WirePacket p{};return !LT_WireParseV1(b.data(),uint32_t(b.size()),&p)&&(p.command&255)==want;}
static std::string body(const Bytes &b){LT_WirePacket p{};check(!LT_WireParseV1(b.data(),uint32_t(b.size()),&p),"Parse v1 response");return std::string(reinterpret_cast<const char *>(b.data()+p.body.offset),p.body.length);}
static bool ip2(const Bytes &b){return b.size()>=4&&!memcmp(b.data(),"IP2:",4);}
static std::string event(LT_IPCore *core,const std::string &code){auto end=clockMs()+5000;while(clockMs()<end){LT_ICEvent2 e{};uint32_t n=0;Bytes bytes(65536);int32_t s=LT_ICRead2(core,&e,bytes.data(),65536,&n);if(s==LT_IC_EMPTY){usleep(1000);continue;}check(!s,"Read event");std::string c(reinterpret_cast<const char *>(bytes.data()),e.code_length),text(reinterpret_cast<const char *>(bytes.data()+e.code_length),e.text_length);if(c=="chat_delivered"||c=="chat_timeout")check(e.peer_length==68,"Delivery carries peer identity");if(c=="chat_authenticated")check(e.kind==LT_IC_MESSAGE&&e.status==LT_IC_OK&&e.peer_length==68,"Semantic verified message status");check(!LT_ICPop2(core,e.generation,e.sequence),"Consume event");if(c==code)return text;}check(false,("Event deadline "+code).c_str());return {};}
static Bytes peerEvents(LT_Chat *peer,std::string *text=nullptr){LT_ChatEvent e{};uint32_t n=0;Bytes wire;while(!LT_ChatPeek(peer,&e,nullptr,0,&n)){Bytes b(n);check(!LT_ChatPeek(peer,&e,b.data(),n,&n),"Peer event");if(e.kind==LT_CHAT_SEND)wire=b;if(e.kind==LT_CHAT_INCOMING&&text)text->assign(reinterpret_cast<const char *>(b.data()),b.size());LT_ChatConsume(peer);}return wire;}
@interface MessageCenter (PumpProbe)
@property(assign) int udpSocket;
- (ssize_t)lt_sendRaw:(NSData *)packet to:(const struct sockaddr_in *)destination;
@end
@interface PumpHost : NSObject <LTIPCoreHost>
@property(assign) NSUInteger failures,timeouts,lastFileState;
@end
@implementation PumpHost
- (void)coreFileEvent:(NSDictionary *)event peer:(NSString *)peer{(void)peer;self.lastFileState=[event[@"state"]unsignedIntValue];}
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)code text:(NSString *)text{(void)text;if([code isEqualToString:@"udp_send_failed"])self.failures++;if([code isEqualToString:@"chat_timeout"])self.timeouts++;}
- (void)coreReceivedMessage:(RecvMessage *)message{(void)message;abort();}
@end
@interface BackpressureCenter : MessageCenter
@property(assign) BOOL busy,fail;
@property(strong) NSMutableArray<NSData *> *attempts;
@end
@implementation BackpressureCenter
- (ssize_t)lt_sendRaw:(NSData *)packet to:(const struct sockaddr_in *)destination{(void)destination;[self.attempts addObject:[packet copy]];if(self.busy){errno=EAGAIN;return -1;}if(self.fail){errno=EIO;return -1;}return (ssize_t)packet.length;}
@end
static Bytes fileOffer(const std::string &identity,LT_CKey *own,const LT_CKey *peer,uint32_t offerPacket=32123){
 LT_IPContainer *message=nullptr,*item=nullptr,*list=nullptr;check(!LT_IPCreate(LT_IP_DICT,&message)&&!LT_IPCreate(LT_IP_DICT,&item)&&!LT_IPCreate(LT_IP_LIST,&list),"File fixture containers");
 auto put=[](LT_IPContainer *d,const char *k,const std::string &v){check(!LT_IPPutBytes(d,(const uint8_t*)k,uint32_t(strlen(k)),span(v),uint32_t(v.size())),"File field");};
 auto number=[](LT_IPContainer *d,const char *k,int64_t v){check(!LT_IPPutInt(d,(const uint8_t*)k,uint32_t(strlen(k)),v),"File integer");};
 number(message,"VER",3);number(message,"PKT",offerPacket);put(message,"UID",identity);put(message,"HID","PEER");number(message,"CMD",32);number(message,"FLG",0xe00100);put(message,"BODY","");
 put(item,"FI","2a");put(item,"FN","remote.bin");put(item,"FS","11");put(item,"MT","123");put(item,"FA","1");
 check(!LT_IPPutContainer(list,nullptr,0,item,LT_IP_DICT)&&!LT_IPPutContainer(message,(const uint8_t*)"FILE",4,list,LT_IP_LIST),"Nested file fixture");
 uint32_t n=0;check(!LT_IPPack(message,LT_IP_FRAME,nullptr,0,&n),"File pack size");Bytes plain(n);check(!LT_IPPack(message,LT_IP_FRAME,plain.data(),n,&n),"File frame");Bytes sealed(60000);check(!LT_CSealFile(own,peer,plain.data(),n,sealed.data(),uint32_t(sealed.size()),&n),"Existing file seal");sealed.resize(n);LT_IPFree(message);LT_IPFree(item);LT_IPFree(list);return sealed;
}
static Bytes fileRequest(const std::string &peer,LT_CKey *key,const LT_CKey *remote,uint32_t offer,uint32_t fileID,const uint8_t transferKey[32]){
 LT_IPContainer *d=nullptr;check(!LT_IPCreate(LT_IP_DICT,&d),"Request dict");
 auto num=[&](const char *k,int64_t v){check(!LT_IPPutInt(d,(const uint8_t*)k,uint32_t(strlen(k)),v),"Request number");};
 auto put=[&](const char *k,const std::string &v){check(!LT_IPPutBytes(d,(const uint8_t*)k,uint32_t(strlen(k)),span(v),uint32_t(v.size())),"Request bytes");};
 std::ostringstream b;b<<std::hex<<offer<<":"<<fileID<<":0:900000:";for(unsigned j=0;j<32;j++){b<<"0123456789abcdef"[transferKey[j]>>4]<<"0123456789abcdef"[transferKey[j]&15];}b<<":"<<std::hex<<55667;
 num("VER",3);num("PKT",55667);put("UID",peer);put("HID","PEER");num("CMD",0x60);num("FLG",0xc00800);put("BODY",b.str());
 uint32_t n=0;check(!LT_IPPack(d,LT_IP_FRAME,nullptr,0,&n),"Request size");Bytes plain(n);check(!LT_IPPack(d,LT_IP_FRAME,plain.data(),n,&n),"Request pack");LT_IPFree(d);Bytes sealed(60000);check(!LT_CSealFile(key,remote,plain.data(),n,sealed.data(),uint32_t(sealed.size()),&n),"Request seal");sealed.resize(n);return sealed;
}
static NSDictionary *fileEvent(LT_IPCore *core){std::string json=event(core,"file_event");if(const char *path=std::getenv("LANTRANS_TEST_FILE_METADATA")){std::ofstream output(path,std::ios::app);output<<json<<"\n";check(bool(output),"Export actual Facade file metadata for Swift boundary regression");}NSDictionary *value=[NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:json.data() length:json.size()] options:0 error:NULL];check([value isKindOfClass:[NSDictionary class]],"Structured native file event");return value;}
int main(){@autoreleasepool{
 PumpHost *listenerHost=[PumpHost new];MessageCenter *probe=[MessageCenter new];
 probe.lt_runtime=[[LTIPRuntime alloc]initWithHost:listenerHost generation:1];uint16_t probePort=0;
 check(![probe lt_bindUDPAddress:htonl(INADDR_LOOPBACK) port:0 boundPort:&probePort]&&probePort,"Shared production listener transaction");
 check((fcntl(probe.udpSocket,F_GETFL,0)&O_NONBLOCK)&&(fcntl(probe.udpSocket,F_GETFD,0)&FD_CLOEXEC),"Nonblocking and close-on-exec before worker publication");
 int broadcast=0;socklen_t optionSize=sizeof(broadcast);check(!getsockopt(probe.udpSocket,SOL_SOCKET,SO_BROADCAST,&broadcast,&optionSize)&&broadcast,"Broadcast permission without active broadcast");
 [probe shutdownServer];check(probe.udpSocket==-1,"Shutdown resets listener descriptor");probePort=999;
 check([probe lt_bindUDPAddress:htonl(INADDR_LOOPBACK) port:0 boundPort:&probePort]==LT_IC_NOT_READY&&!probePort&&probe.udpSocket==-1,"Stopped runtime rejects setup with cleared output");

 char temp[]="/tmp/lantrans-discovery-pump.XXXXXX";check(mkdtemp(temp),"Test root");char *canonical=realpath(temp,nullptr);check(canonical,"Resolve root");std::string root(canonical);free(canonical);auto path=root+"/keys";
 LT_IPCore *core=nullptr;check(!LT_ICCreate(&core)&&!LT_ICTestPrepare(core,span(path),uint32_t(path.size())),"Test-only prepared core");
 const std::string name="LanTrans loopback";check(!LT_ICSetProfile(core,span(name),uint32_t(name.size())),"Profile flows to serialized discovery");UDP occupied;uint16_t rejected=999;
 check(LT_ICTestBindLoopback(core,occupied.port,&rejected)==LT_IC_BUSY&&!rejected,"Occupied port rolls back without fallback");
 uint16_t macPort=0;check(!LT_ICTestStartLoopback(core,&macPort)&&macPort,"Original UDP worker and registered pump on temporary loopback port");
 uint16_t duplicate=999;check(LT_ICTestStartLoopback(core,&duplicate)==LT_IC_BUSY&&!duplicate,"Duplicate start preserves original listener");
 int contender=socket(AF_INET,SOCK_DGRAM,0);check(contender>=0,"Contending descriptor");
 sockaddr_in conflict{};conflict.sin_family=AF_INET;conflict.sin_addr.s_addr=htonl(INADDR_LOOPBACK);conflict.sin_port=htons(macPort);
 check(bind(contender,(sockaddr *)&conflict,sizeof(conflict))<0&&errno==EADDRINUSE,"Listener excludes second endpoint owner");close(contender);

 UDP remote,badSource;auto peerToken="LT3-"+std::string(64,'b'),localToken="LT3-"+std::string(64,'a');LT_CKey *rawKey=nullptr;check(!LT_MacCryptoKeyGenerate(&rawKey),"Ephemeral peer");lt_chat::Key peerKey(rawKey,LT_MacCryptoKeyFree);auto peerDer=lt_chat::exportPublic(peerKey.get());auto answer=lt_chat::publicAnswer(peerKey.get(),0x40500004);answer.replace(0,8,"65920006");
 remote.send(v1(peerToken,0x72,"40500004"),macPort);event(core,"key_without_discovery");
 remote.send(v1(peerToken,0x03c00001,"Synthetic peer"),macPort);remote.receive(macPort,[](const Bytes &b){return mode(b,0x72);});
 remote.send(v1(peerToken,0x72,"65920006"),macPort);auto publicReply=remote.receive(macPort,[](const Bytes &b){return mode(b,0x73);});auto publicBody=body(publicReply);auto macPublic=lt_chat::parsePublicAnswer(span(publicBody),uint32_t(publicBody.size()));auto macDer=lt_chat::exportPublic(macPublic.get());uint32_t n=0;check(LT_ICCopyPublicKey(core,nullptr,0,&n)==LT_IC_BUFFER,"Own public size");Bytes actual(n);check(!LT_ICCopyPublicKey(core,actual.data(),n,&n)&&actual==macDer,"Key exchange uses same Store-owned public key");
 bool sawProfile=false;for(const auto &b:remote.observed)if(mode(b,3)&&body(b)==name)sawProfile=true;check(sawProfile,"Original receive pipeline returns serialized LanTrans profile");
 badSource.send(v1(peerToken,0x73,answer),macPort);event(core,"key_without_discovery");remote.send(v1(peerToken,0x73,"40500004:10001-00"),macPort);event(core,"peer_key_rejected");uint32_t pending=0,configured=0;check(!LT_ICPeerCounts(core,&pending,&configured)&&!pending&&!configured,"Wrong source/bad key create no proposal");
 remote.send(v1(peerToken,0x73,answer),macPort);check(event(core,"peer_offer_ready")==peerToken,"Actual discovered key creates explicit proposal event");LT_ICPeerOffer offer{};check(!LT_ICPeerAt(core,0,&offer)&&!offer.known&&!offer.configured&&offer.port==remote.port,"Wire endpoint retained, not auto-trusted");auto fingerprint=lt_chat::fingerprint(peerDer);check(!memcmp(offer.fingerprint,fingerprint.data(),64),"Offered fingerprint matches actual peer key");
 LT_ICState unconfirmedState{};LT_ICPeerFileCapabilities unconfirmedCaps{};check(!LT_ICGetState(core,&unconfirmedState)&&!LT_ICGetPeerFileCapabilities(core,unconfirmedState.generation,span(peerToken),68,&unconfirmedCaps)&&unconfirmedCaps.crypto==0x65920006&&!(unconfirmedCaps.flags&1),"Unconfirmed key capability observation never claims pinned lane");
 const std::string fromMac="hello through original socket";check(LT_ICSendTextTo(core,span(peerToken),68,span(fromMac),uint32_t(fromMac.size()))==LT_IC_NOT_READY,"No encrypted chat before explicit consent");check(LT_ICTestEnableFiles(core,span(peerToken),68)==LT_IC_NOT_READY,"Unconfirmed file enable rolls back TCP only");check(!LT_ICConfirmPeer(core,offer.peer,68,offer.ticket,offer.fingerprint,64),"Explicit fixture fingerprint confirmation");
 // Read-only capability observations use real discovery/key-answer packets.
 LT_ICState capabilityState{};check(!LT_ICGetState(core,&capabilityState),"Capability native generation");
 auto capabilities=[&](){LT_ICPeerFileCapabilities value{};check(!LT_ICGetPeerFileCapabilities(core,capabilityState.generation,span(peerToken),68,&value),"Capability snapshot");return value;};
 auto waitCapabilities=[&](uint32_t crypto,uint32_t flagMask,uint32_t flags){auto end=clockMs()+3000;LT_ICPeerFileCapabilities value{};do{value=capabilities();if(value.crypto==crypto&&(value.flags&flagMask)==flags)return value;usleep(1000);}while(clockMs()<end);check(false,"Capability observation deadline");return value;};
 auto observedCaps=capabilities();check(observedCaps.struct_size==48&&observedCaps.crypto==0x65920006&&observedCaps.ticket==offer.ticket&&(observedCaps.flags&1)&&!(observedCaps.flags&8),"Actual Windows capability reference mask retained, never inferred modern CTR from host options");
 LT_ICPeerFileCapabilities rejectedCaps;memset(&rejectedCaps,0x5a,sizeof(rejectedCaps));LT_ICPeerFileCapabilities zeroCaps{};
 check(LT_ICGetPeerFileCapabilities(core,capabilityState.generation+1,span(peerToken),68,&rejectedCaps)==LT_IC_NOT_READY&&!memcmp(&rejectedCaps,&zeroCaps,sizeof(zeroCaps)),"Old generation clears full capability output");
 auto completeAnswer=lt_chat::publicAnswer(peerKey.get(),0x41d00004);
 remote.send(v1(peerToken,0x03e40003,"Synthetic full file peer"),macPort);remote.send(v1(peerToken,0x73,completeAnswer),macPort);
 auto fullCaps=waitCapabilities(0x41d00004,31,31);check(fullCaps.revision>observedCaps.revision&&fullCaps.ticket==offer.ticket&&fullCaps.port==remote.port,"Independent host and crypto observations bound to original confirmed ticket/endpoint");
 badSource.send(v1(peerToken,0x73,answer),macPort);event(core,"key_without_discovery");auto unchangedCaps=capabilities();check(unchangedCaps.crypto==fullCaps.crypto&&unchangedCaps.revision==fullCaps.revision,"Wrong-source key answer cannot overwrite capability observation");
 auto modernOnly=lt_chat::publicAnswer(peerKey.get(),0x40500004);remote.send(v1(peerToken,0x73,modernOnly),macPort);
 auto downgraded=waitCapabilities(0x40500004,31,15);check(downgraded.revision>fullCaps.revision&&downgraded.ticket==offer.ticket,"Missing PACKETNO_IV is not a legacy file-body capability");
 remote.send(v1(peerToken,0x73,"40500004:10001-00"),macPort);event(core,"peer_key_rejected");auto malformed=waitCapabilities(0,24,0);check(malformed.revision>downgraded.revision&&(malformed.flags&1),"Malformed answer revokes crypto observation without dropping confirmed chat");
 remote.send(v1(peerToken,0x73,completeAnswer),macPort);fullCaps=waitCapabilities(0x41d00004,31,31);
 remote.send(v1(peerToken,0x03c00003,"Synthetic no attachment"),macPort);auto noFile=waitCapabilities(0x41d00004,4,0);check(noFile.revision>fullCaps.revision,"Host attachment capability loss revises observation independently of crypto");
 remote.send(v1(peerToken,0x03e40003,"Synthetic full file peer"),macPort);fullCaps=waitCapabilities(0x41d00004,31,31);
 remote.send(v1(peerToken,0x03e40002,""),macPort);auto exited=waitCapabilities(0x41d00004,2,0);check(exited.revision>fullCaps.revision,"Source EXIT invalidates online observation revision");
 remote.send(v1(peerToken,0x03e40001,"Synthetic full file peer"),macPort);fullCaps=waitCapabilities(0x41d00004,31,31);
 badSource.send(v1(peerToken,0x03e40002,""),macPort);usleep(20000);check(capabilities().ticket==offer.ticket,"Wrong-endpoint EXIT preserves active ticket");
 badSource.send(v1(peerToken,0x03e40003,"Moved endpoint"),macPort);event(core,"peer_endpoint_changed");LT_ICPeerFileCapabilities moved{};
 check(LT_ICGetPeerFileCapabilities(core,capabilityState.generation,span(peerToken),68,&moved)==LT_IC_NOT_READY&&!moved.ticket,"Endpoint replacement removes stale capability authorization");
 remote.send(v1(peerToken,0x73,completeAnswer),macPort);event(core,"key_without_discovery");
 remote.send(v1(peerToken,0x03e40001,"Restored endpoint"),macPort);remote.send(v1(peerToken,0x73,completeAnswer),macPort);event(core,"peer_offer_ready");
 auto previousTicket=offer.ticket;check(!LT_ICPeerAt(core,0,&offer)&&offer.known&&offer.ticket!=previousTicket&&offer.port==remote.port,"Same persistent pin yields a fresh endpoint-bound ticket");
 check(!LT_ICConfirmPeer(core,offer.peer,68,offer.ticket,offer.fingerprint,64),"Reauthenticate recovered endpoint against existing pin");waitCapabilities(0x41d00004,31,31);
 std::cout<<"PASS native host/crypto capability observations, real reference65920006, confirmed ticket/endpoint/revision, downgrade/malformed/source/EXIT revocation; not local file readiness\n";
 // Native checked readiness: actual original TCP bind, then atomic actor checks.
 LT_ICFileContext context{};auto prepare=[&](){check(!LT_ICFilesPrepare(core,capabilityState.generation,span(peerToken),68,&context),"Prepare checked file context");};
 remote.send(v1(peerToken,0x03c00003,"No file host"),macPort);waitCapabilities(0x41d00004,4,0);prepare();check(context.state==0&&!context.context&&context.error==LT_IC_NOT_READY,"No host capability gives unavailable context");
 remote.send(v1(peerToken,0x03e40003,"File host"),macPort);waitCapabilities(0x41d00004,31,31);
 remote.send(v1(peerToken,0x73,answer),macPort);waitCapabilities(0x65920006,31,23); // Actual Windows declaration lacks CTR; legacy packet-IV subset is sufficient.
 int tcpContender=socket(AF_INET,SOCK_STREAM,0);check(tcpContender>=0,"TCP contender socket");sockaddr_in busy{};busy.sin_family=AF_INET;busy.sin_addr.s_addr=htonl(INADDR_LOOPBACK);busy.sin_port=htons(macPort);
 check(!bind(tcpContender,(sockaddr*)&busy,sizeof(busy))&&!listen(tcpContender,1),"Occupy original TCP port");prepare();check(context.state==2&&context.error==LT_IC_BUSY&&!context.context,"TCP conflict cannot mint ready token");close(tcpContender);
 prepare();check(context.state==1&&context.context&&context.ticket==offer.ticket,"Ready only after original listener enabled");auto firstContext=context;prepare();check(!memcmp(&context,&firstContext,sizeof(context)),"Repeated prepare retains exact context");
 auto checkedFixture=root+"/checked-source.bin";{std::ofstream f(checkedFixture);f<<"checked";}
 uint64_t checkedOffer=999;
 check(LT_ICFileCommand(core,context.generation,span(peerToken),68,1,0,span(checkedFixture),uint32_t(checkedFixture.size()),&checkedOffer)==LT_IC_NOT_READY&&!checkedOffer,"Raw command cannot downgrade checked lane");
 auto checkedCommand=[&](const LT_ICFileContext &c,uint32_t op,uint64_t id){return LT_ICFileCommandInContext(core,&c,span(peerToken),68,op,id,op<=2?span(checkedFixture):nullptr,op<=2?uint32_t(checkedFixture.size()):0,&checkedOffer);};
 check(!checkedCommand(context,1,0)&&checkedOffer,"Checked offer accepted");auto checkedEvent=fileEvent(core);check(std::stoull([checkedEvent[@"context"]UTF8String])==context.context,"File event carries exact local context");remote.receive(macPort,ip2);
 check(!checkedCommand(context,3,checkedOffer),"Checked cancel accepted");fileEvent(core);
 remote.send(v1(peerToken,0x03c00003,"Lose host capability"),macPort);waitCapabilities(0x65920006,4,0);
 check(checkedCommand(firstContext,1,0)==LT_IC_NOT_READY&&!checkedOffer,"Capability change revokes old commands before prepare");prepare();check(context.state==0&&!context.context,"Prepare withdraws revoked listener readiness");
 remote.send(v1(peerToken,0x03e40003,"Restore host capability"),macPort);waitCapabilities(0x65920006,31,23);prepare();check(context.state==1&&context.context>firstContext.context&&context.generation==firstContext.generation,"Recovery creates new nonreused context in same native generation");
 for(uint32_t op:{1u,2u,3u,4u})check(checkedCommand(firstContext,op,op==1?0:1)==LT_IC_NOT_READY&&!checkedOffer,"Old context cannot offer/cancel/reject recovered lane");
 auto wrong=context;wrong.ticket++;check(checkedCommand(wrong,1,0)==LT_IC_NOT_READY&&!checkedOffer,"Ticket mismatch refused");wrong=context;wrong.revision++;check(checkedCommand(wrong,1,0)==LT_IC_NOT_READY&&!checkedOffer,"Revision mismatch refused");
 check(!checkedCommand(context,1,0)&&checkedOffer,"Recovered context offers successfully");fileEvent(core);remote.receive(macPort,ip2);check(!checkedCommand(context,3,checkedOffer),"Recovered context cancels");fileEvent(core);
 remote.send(v1(peerToken,0x03e40002,""),macPort);waitCapabilities(0x65920006,2,0);check(checkedCommand(context,1,0)==LT_IC_NOT_READY&&!checkedOffer,"EXIT immediately revokes context");prepare();check(context.state==0&&!context.context,"EXIT readiness withdrawn");
 remote.send(v1(peerToken,0x03e40001,"Restore online"),macPort);waitCapabilities(0x65920006,31,23);
 std::cout<<"PASS checked original TCP readiness/conflict/recovery, context/ticket/revision atomic admission, capability/EXIT revocation, raw downgrade refused; subsequent chat remains independent\n";
 LT_DEndpoint macEndpoint{{127,0,0,1},macPort};LT_Chat *rawChat=nullptr;check(!LT_ChatCreate(span(peerToken),68,span(localToken),68,span("PEER"),4,&macEndpoint,peerKey.get(),macPublic.get(),800,0,&rawChat),"Existing independent peer state");std::unique_ptr<LT_Chat,decltype(&LT_ChatFree)> peer(rawChat,LT_ChatFree);auto epoch=clockMs();auto now=[&](){return clockMs()-epoch;};
 uint32_t tracked=0;check(!LT_ICSendTextTracked(core,span(peerToken),68,span(fromMac),uint32_t(fromMac.size()),&tracked)&&tracked,"Queue tracked outgoing text");auto first=remote.receive(macPort,ip2);auto retry=remote.receive(macPort,ip2);check(first==retry,"Registered tick retries exact retained envelope over original socket");check(!LT_ChatReceive(peer.get(),retry.data(),uint32_t(retry.size()),&macEndpoint,now()),"Peer opens original-socket envelope");std::string received;auto ack=peerEvents(peer.get(),&received);check(received==fromMac&&!ack.empty(),"Peer receives complete text and creates receipt");remote.send(ack,macPort);check(event(core,"chat_delivered")==std::to_string(tracked),"Receipt matches tracked packet");
 std::string large(16384,'x');uint32_t packet=0;check(!LT_ChatSend(peer.get(),span(large),uint32_t(large.size()),now(),&packet),"Peer seals maximum chat body");auto incoming=peerEvents(peer.get());remote.send(incoming,macPort);check(event(core,"chat_authenticated")==large,"Original nonblocking receive preserves full authenticated maximum body");auto macAck=remote.receive(macPort,[](const Bytes &b){return mode(b,0x21);});check(!LT_ChatReceive(peer.get(),macAck.data(),uint32_t(macAck.size()),&macEndpoint,now()),"Original pump returns real receipt");peerEvents(peer.get());LT_ChatStats stats{};check(!LT_ChatStatus(peer.get(),&stats)&&!stats.pending,"Peer confirms delivery");
 // Full Facade -> directory -> existing file runner -> original UDP pump.
 LT_ICState fileState{};check(!LT_ICGetState(core,&fileState),"Native file generation");
 check(LT_ICFilesEnable(core,fileState.generation+1,span(peerToken),68)==LT_IC_NOT_READY,"Stale generation cannot bind file listener");
 check(!LT_ICFilesEnable(core,fileState.generation,span(peerToken),68),"Public enable confirmed single file lane");
 check(LT_ICTestEnableFiles(core,span(peerToken),68)==LT_IC_BUSY,"Second file lane rejected");
 auto fixture=root+"/source.bin";{std::ofstream out(fixture);out<<"fixture-17-bytes!!";}
 uint64_t publicOffer=0;check(!LT_ICFileCommand(core,fileState.generation,span(peerToken),68,1,0,span(fixture),uint32_t(fixture.size()),&publicOffer)&&publicOffer,"Public successful selected source offer");
 NSDictionary *offered=fileEvent(core);check([offered[@"state"]unsignedIntValue]==1&&std::string([offered[@"transfer"]UTF8String])==std::to_string(publicOffer),"Facade file offer metadata uses exact64 transfer");
 auto offerWire=remote.receive(macPort,ip2);Bytes plain(60000);uint32_t opened=0;check(!LT_COpen(peerKey.get(),macPublic.get(),offerWire.data(),uint32_t(offerWire.size()),plain.data(),uint32_t(plain.size()),&opened),"Independent peer opens existing file offer");
 LT_IPContainer *dict=nullptr;uint32_t used=0,index=0;check(!LT_IPParse(plain.data(),opened,LT_IP_FRAME,&dict,&used)&&!LT_IPFind(dict,(const uint8_t*)"FILE",4,&index),"Pump emits actual attachment wire, not Chat BODY");
 int64_t wireOffer=0,wireFile=0;check(!LT_IPFind(dict,(const uint8_t*)"PKT",3,&index)&&!LT_IPInt(dict,index,&wireOffer),"Original offer packet");
 LT_IPContainer *list=nullptr,*entry=nullptr;check(!LT_IPFind(dict,(const uint8_t*)"FILE",4,&index)&&!LT_IPReadContainer(dict,index,LT_IP_LIST,&list)&&!LT_IPReadContainer(list,0,LT_IP_DICT,&entry)&&!LT_IPFind(entry,(const uint8_t*)"FI",2,&index)&&!LT_IPInt(entry,index,&wireFile),"File ID");LT_IPFree(entry);LT_IPFree(list);LT_IPFree(dict);
 // Actual TCP ciphertext stream through the original listener and existing grant.
 uint8_t transferKey[32];memset(transferKey,0x5a,sizeof(transferKey));auto request=fileRequest(peerToken,peerKey.get(),macPublic.get(),uint32_t(wireOffer),uint32_t(wireFile),transferKey);
 int stream=socket(AF_INET,SOCK_STREAM,0);check(stream>=0,"File TCP peer");timeval timeout{3,0};setsockopt(stream,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout));sockaddr_in tcpTo{};tcpTo.sin_family=AF_INET;tcpTo.sin_addr.s_addr=htonl(INADDR_LOOPBACK);tcpTo.sin_port=htons(macPort);check(!connect(stream,(sockaddr*)&tcpTo,sizeof(tcpTo)),"Connect original TCP listener");
 size_t offset=0;while(offset<request.size()){auto sent=send(stream,request.data()+offset,request.size()-offset,0);check(sent>0,"Send authenticated file request");offset+=size_t(sent);}
 std::string expected="fixture-17-bytes!!";Bytes ciphertext(expected.size());offset=0;while(offset<ciphertext.size()){auto got=recv(stream,ciphertext.data()+offset,ciphertext.size()-offset,0);check(got>0,"Receive exact encrypted file body");offset+=size_t(got);}close(stream);
 uint8_t iv[16]={};std::string packetText="55667";memcpy(iv,packetText.data(),packetText.size());LT_MacCtr *ctr=nullptr;check(!LT_MacFileCtrCreate(transferKey,iv,&ctr),"Test peer file CTR");Bytes decoded(expected.size());uint32_t written=0;check(!LT_MacCtrUpdate(ctr,ciphertext.data(),uint32_t(ciphertext.size()),decoded.data(),uint32_t(decoded.size()),&written),"Open actual TCP stream");LT_MacCtrFree(ctr);check(std::string(decoded.begin(),decoded.end())==expected,"Exact file bytes match selected fixture");
 NSDictionary *complete=nil;do{complete=fileEvent(core);}while([complete[@"state"]unsignedIntValue]==3);check([complete[@"state"]unsignedIntValue]==4&&std::string([complete[@"completed"]UTF8String])==std::to_string(expected.size()),"Facade file stream completion");
 uint64_t resultTransfer=99;auto missing=root+"/missing.bin";auto otherPeer="LT3-"+std::string(64,'c');
 check(LT_ICFileCommand(core,fileState.generation+1,span(peerToken),68,1,0,span(missing),uint32_t(missing.size()),&resultTransfer)==LT_IC_NOT_READY&&!resultTransfer,"Stale file command clears output");
 check(LT_ICFileCommand(core,fileState.generation,span(otherPeer),68,1,0,span(missing),uint32_t(missing.size()),&resultTransfer)==LT_IC_NOT_READY&&!resultTransfer,"Wrong peer file command rejected");
 check(!LT_ICFileCommand(core,fileState.generation,span(peerToken),68,1,0,span(missing),uint32_t(missing.size()),&resultTransfer)&&resultTransfer,"Public offer allocates native transfer");NSDictionary *failedSource=fileEvent(core);check([failedSource[@"state"]unsignedIntValue]==7&&[failedSource[@"name"]isEqual:@""],"Public failed-source event");
 remote.send(fileOffer(peerToken,peerKey.get(),macPublic.get()),macPort);NSDictionary *incomingFile=fileEvent(core);uint64_t incomingID=std::stoull(std::string([incomingFile[@"transfer"]UTF8String]));
 check([incomingFile[@"state"]unsignedIntValue]==2&&incomingID>=(uint64_t(1)<<63),"Authenticated file routed before Chat and full64 incoming ID preserved");
 remote.receive(macPort,[](const Bytes &b){return mode(b,0x21);});
 check(LT_ICFileCommand(core,fileState.generation,span(peerToken),68,4,incomingID+1,nullptr,0,&resultTransfer)==LT_IC_NOT_READY&&!resultTransfer,"Wrong incoming transfer cannot reject current offer");
 check(!LT_ICFileCommand(core,fileState.generation,span(peerToken),68,4,incomingID,nullptr,0,&resultTransfer)&&resultTransfer==incomingID,"Public reject preserves full64 incoming ID");check([fileEvent(core)[@"state"]unsignedIntValue]==8,"Incoming reject event");
 // Incoming success uses public Save only after explicit fixture destination selection.
 int peerListener=socket(AF_INET,SOCK_STREAM,0);check(peerListener>=0,"Peer TCP listener");int reuse=1;setsockopt(peerListener,SOL_SOCKET,SO_REUSEADDR,&reuse,sizeof(reuse));sockaddr_in peerAddress{};peerAddress.sin_family=AF_INET;peerAddress.sin_addr.s_addr=htonl(INADDR_LOOPBACK);peerAddress.sin_port=htons(remote.port);check(!bind(peerListener,(sockaddr*)&peerAddress,sizeof(peerAddress))&&!listen(peerListener,1),"Peer single file listener");
 auto saved=root+"/saved-public.bin";remote.send(fileOffer(peerToken,peerKey.get(),macPublic.get(),32124),macPort);NSDictionary *toSave=fileEvent(core);uint64_t saveID=std::stoull(std::string([toSave[@"transfer"]UTF8String]));check([toSave[@"state"]unsignedIntValue]==2&&saveID!=incomingID&&!std::filesystem::exists(saved),"No target exists before explicit Save");
 check(!LT_ICFileCommand(core,fileState.generation,span(peerToken),68,2,saveID,span(saved),uint32_t(saved.size()),&resultTransfer)&&resultTransfer==saveID,"Public save authorized exact incoming transfer");
 pollfd listening{peerListener,POLLIN,0};check(poll(&listening,1,3000)>0,"Mac connects only after Save");int upload=accept(peerListener,nullptr,nullptr);check(upload>=0,"Peer accepted file request");setsockopt(upload,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout));
 Bytes saveRequest;LT_IPContainer *envelope=nullptr;uint32_t consumed=0;while(true){uint8_t chunk[4096];auto n=recv(upload,chunk,sizeof(chunk),0);check(n>0&&saveRequest.size()+size_t(n)<=60000,"Read bounded sealed save request");saveRequest.insert(saveRequest.end(),chunk,chunk+n);if(!LT_IPParse(saveRequest.data(),uint32_t(saveRequest.size()),LT_IP_FRAME,&envelope,&consumed))break;}LT_IPFree(envelope);
 Bytes savePlain(60000);uint32_t saveLength=0;check(!LT_COpen(peerKey.get(),macPublic.get(),saveRequest.data(),uint32_t(saveRequest.size()),savePlain.data(),uint32_t(savePlain.size()),&saveLength),"Peer authenticates actual Save request");LT_IPContainer *saveFrame=nullptr;check(!LT_IPParse(savePlain.data(),saveLength,LT_IP_FRAME,&saveFrame,&consumed),"Save frame");
 int64_t savePacket=0;check(!LT_IPFind(saveFrame,(const uint8_t*)"PKT",3,&index)&&!LT_IPInt(saveFrame,index,&savePacket),"Save request packet");check(!LT_IPFind(saveFrame,(const uint8_t*)"BODY",4,&index),"Save request BODY");LT_IPBytes k{},v{};check(!LT_IPEntry(saveFrame,index,&k,&v),"Save request fields");std::stringstream fields(std::string((const char*)v.data,v.length));std::vector<std::string> parts;std::string part;while(std::getline(fields,part,':'))parts.push_back(part);check(parts.size()==6&&parts[2]=="0"&&parts[4].size()==64,"Save stream parameters");uint8_t saveKey[32];for(unsigned n=0;n<32;n++)saveKey[n]=uint8_t(std::stoul(parts[4].substr(n*2,2),nullptr,16));LT_IPFree(saveFrame);
 memset(iv,0,sizeof(iv));packetText=std::to_string(savePacket);memcpy(iv,packetText.data(),packetText.size());std::string incomingBody="incoming-payload!";check(incomingBody.size()==17,"Incoming fixture size");check(!LT_MacFileCtrCreate(saveKey,iv,&ctr),"Peer upload CTR");Bytes uploadBytes(incomingBody.size());check(!LT_MacCtrUpdate(ctr,(const uint8_t*)incomingBody.data(),uint32_t(incomingBody.size()),uploadBytes.data(),uint32_t(uploadBytes.size()),&written),"Seal incoming body");LT_MacCtrFree(ctr);offset=0;while(offset<uploadBytes.size()){auto n=send(upload,uploadBytes.data()+offset,uploadBytes.size()-offset,0);check(n>0,"Send incoming file ciphertext");offset+=size_t(n);}close(upload);close(peerListener);
 do{complete=fileEvent(core);}while([complete[@"state"]unsignedIntValue]==3);check([complete[@"state"]unsignedIntValue]==5,"Public Save reaches fsync/commit");std::ifstream savedInput(saved,std::ios::binary);std::string savedBody((std::istreambuf_iterator<char>(savedInput)),{});check(savedBody==incomingBody,"Exact incoming bytes durably saved");
 // A new valid offer cannot replace an existing target, even after explicit Save.
 remote.send(fileOffer(peerToken,peerKey.get(),macPublic.get(),32125),macPort);NSDictionary *blockedSave=fileEvent(core);uint64_t blockedID=std::stoull(std::string([blockedSave[@"transfer"]UTF8String]));check([blockedSave[@"state"]unsignedIntValue]==2,"Second incoming pending");check(!LT_ICFileCommand(core,fileState.generation,span(peerToken),68,2,blockedID,span(saved),uint32_t(saved.size()),&resultTransfer),"Existing target selection queues validation");do{complete=fileEvent(core);}while([complete[@"state"]unsignedIntValue]==3);check([complete[@"state"]unsignedIntValue]==7&&[complete[@"error"]intValue]==4,"Existing target rejected without overwrite");std::ifstream preserved(saved,std::ios::binary);check(std::string((std::istreambuf_iterator<char>(preserved)),{})==incomingBody,"Existing content preserved");for(auto &entry:std::filesystem::directory_iterator(root))check(entry.path().extension()!=".part","No orphan part after commit/rejection");
 check(!LT_ICTestFileCommand(core,1,78,span(fixture),uint32_t(fixture.size())),"Stop with active outgoing file");check([fileEvent(core)[@"state"]unsignedIntValue]==1,"Active file before Stop");
 auto stopping=clockMs();check(!LT_ICStop(core)&&clockMs()-stopping<5000,"Stop cancels pump and waits real UDP worker");check(checkedCommand(firstContext,1,0)==LT_IC_NOT_READY&&!checkedOffer,"Stopped handle refuses prior context");LT_ICFree(core); // A separate explicit bind proves the old descriptor/port is released.
 int proof=socket(AF_INET,SOCK_DGRAM,0);sockaddr_in closed{};closed.sin_family=AF_INET;closed.sin_addr.s_addr=htonl(INADDR_LOOPBACK);closed.sin_port=htons(macPort);check(proof>=0&&!bind(proof,(sockaddr *)&closed,sizeof(closed)),"Original listening port released");close(proof);int tcpProof=socket(AF_INET,SOCK_STREAM,0);check(tcpProof>=0&&connect(tcpProof,(sockaddr*)&closed,sizeof(closed))<0&&errno==ECONNREFUSED,"Facade Stop no longer accepts file TCP after runner join");close(tcpProof);
 MessageCenter *restarted=[MessageCenter new];restarted.lt_runtime=[[LTIPRuntime alloc]initWithHost:listenerHost generation:2];uint16_t restartedPort=0;check(![restarted lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:macPort boundPort:&restartedPort]&&restartedPort==macPort,"Original TCP helper immediately rebinds after successful file stream and Stop");[restarted shutdownServer];
 // Deterministic errno seam in a test subclass: no production override API.
 auto fakePath=root+"/fake";LT_ICProviders *p=nullptr;const char *reason=nullptr;check(!LT_ICProvidersCreateTest(span(fakePath),uint32_t(fakePath.size()),&p,&reason),"Separate isolated provider for errno test");PumpHost *host=[PumpHost new];LTIPPeerDirectory *directory=[[LTIPPeerDirectory alloc]initWithProviders:p host:host];LT_DEndpoint endpoint{{127,0,0,1},remote.port};NSData *token=[NSData dataWithBytes:span(peerToken) length:68],*der=[NSData dataWithBytes:peerDer.data() length:peerDer.size()];NSDictionary *snapshot=nil;check(![directory offerPeer:token key:der endpoint:endpoint snapshot:&snapshot]&&![directory confirmPeer:token ticket:[snapshot[@"ticket"]unsignedLongLongValue] fingerprint:snapshot[@"fingerprint"]],"Fixture-only configured directory");
 BackpressureCenter *fake=[BackpressureCenter new];fake.attempts=[NSMutableArray new];fake.lt_runtime=[[LTIPRuntime alloc]initWithHost:host generation:1];fake.lt_chatLane=directory;fake.lt_host=host;fake.udpSocket=socket(AF_INET,SOCK_DGRAM,0);check(fake.udpSocket>=0,"Owned fake-send descriptor");NSData *text=[@"retained" dataUsingEncoding:NSUTF8StringEncoding];check(![directory sendToPeer:token text:text],"Queued frame for errno seam");NSDictionary *lease=[directory peekOutbound];fake.busy=YES;check([fake lt_pumpTransport]==LT_IC_BUSY&&[directory peekOutbound]==lease&&!host.failures,"EAGAIN retains exact lease without reporting delivery/failure");fake.busy=NO;check([fake lt_pumpTransport]==LT_IC_OK&&fake.attempts.count>=2&&[fake.attempts[0] isEqual:fake.attempts[1]],"Retry sends exact same retained bytes");check(![directory sendToPeer:token text:text],"Fatal-error fixture");fake.fail=YES;check([fake lt_pumpTransport]==LT_IC_ERROR&&host.failures==1&&![directory peekOutbound],"Permanent send error reported and does not wedge lease");fake.fail=NO;check(![directory sendToPeer:token text:text],"Expiry fixture");fake.busy=YES;check([fake lt_pumpTransport]==LT_IC_BUSY,"Hold actual leased packet under backpressure");NSUInteger attempts=fake.attempts.count;auto expiry=clockMs()+10100;while(clockMs()<expiry)usleep(10000);fake.busy=NO;check([fake lt_pumpTransport]==LT_IC_OK&&fake.attempts.count==attempts&&host.timeouts>0&&![directory peekOutbound],"Timed-out packet is never sent later after EAGAIN clears");// File lifecycle regression: retained EAGAIN lease and unleased queue both revoke.
 uint16_t filePort=0;check(![fake lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:0 boundPort:&filePort],"Fake original TCP owner");
 check(![directory enableFiles:token udp:fake.udpSocket listener:[[fake valueForKey:@"tcpSocket"]intValue] generation:1],"Fake file context");
 NSData *sourcePath=[NSData dataWithBytes:fixture.data() length:fixture.size()];
 auto waitFile=[&](NSUInteger wanted){auto until=clockMs()+3000;while(clockMs()<until){check(![directory tick],"File tick");if(host.lastFileState==wanted)return;usleep(1000);}check(false,"File lifecycle state deadline");};
 fake.busy=YES;host.lastFileState=0;check(![directory fileCommand:1 transfer:901 path:sourcePath],"Offer before backpressure cancel");waitFile(1);
 auto untilLease=clockMs()+3000;NSDictionary *oldFile=nil;while(clockMs()<untilLease){[fake lt_pumpTransport];oldFile=[directory peekOutbound];if([oldFile[@"file"]boolValue])break;usleep(1000);}check(oldFile&&[oldFile[@"file"]boolValue],"Real file offer retained on EAGAIN");
 check(![directory fileCommand:3 transfer:901 path:[NSData data]],"Cancel retained file invitation");waitFile(6);NSUInteger sentBefore=fake.attempts.count;fake.busy=NO;
 check([fake lt_pumpTransport]==LT_IC_OK&&fake.attempts.count==sentBefore&&! [directory peekOutbound],"No cancelled EAGAIN invitation sent after state6");
 host.lastFileState=0;check(![directory fileCommand:1 transfer:902 path:sourcePath],"Unleased invitation");waitFile(1);check(![directory fileCommand:3 transfer:902 path:[NSData data]],"Cancel unleased invitation");waitFile(6);
 check([fake lt_pumpTransport]==LT_IC_OK&&fake.attempts.count==sentBefore&&! [directory peekOutbound],"Queued invitation revoked before lease");
 host.lastFileState=0;check(![directory fileCommand:1 transfer:903 path:sourcePath],"New transfer after ordinary cancellation");waitFile(1);auto newUntil=clockMs()+3000;while(fake.attempts.count==sentBefore&&clockMs()<newUntil){[fake lt_pumpTransport];usleep(1000);}
 check(fake.attempts.count>sentBefore&&![fake.attempts.lastObject isEqual:oldFile[@"packet"]],"New transfer can invite without closing file lane");
 [directory stopFiles];
 [fake shutdownServer];[directory stop];fake.lt_chatLane=nil;fake.lt_host=nil;fake.lt_runtime=nil;LT_ICProvidersFree(p);std::filesystem::remove_all(root);
 std::cout<<"PASS B3B2B discovery/pump: original UDP discovery/key exchange, explicit proposal/confirmation, encrypted socket retry/receipt/max-body reply, nonblocking shutdown, EAGAIN lease and fatal error; loopback only\n";
}return 0;}
