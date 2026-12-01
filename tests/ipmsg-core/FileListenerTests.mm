#import <Cocoa/Cocoa.h>
#import "CoreListener.h"
#import "CoreRuntime.h"
#include "CoreFileContext.h"
#include "FileHostBridge.h"
#include "platform/macos/ChatStore.h"
#include <arpa/inet.h>
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>
#include <cassert>
#include <filesystem>
#include <iostream>
@interface MessageCenter (FileProbe)
@property(assign) int tcpSocket;
@end
@interface ListenerHost:NSObject<LTIPCoreHost>
@end
@implementation ListenerHost
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)c text:(NSString *)t{(void)c;(void)t;}
- (void)coreReceivedMessage:(RecvMessage *)m{(void)m;abort();}
@end
int main(){@autoreleasepool{
 char temp[]="/tmp/lantrans-file-context.XXXXXX";assert(mkdtemp(temp));char *canonical=realpath(temp,nullptr);assert(canonical);std::string root(canonical);free(canonical);auto path=root+"/store";
 LT_ICProviders *providers=nullptr;const char *reason=nullptr;assert(!LT_ICProvidersCreateTest((const uint8_t*)path.data(),uint32_t(path.size()),&providers,&reason));
 LT_CKey *raw=nullptr;assert(!LT_MacCryptoKeyGenerate(&raw));lt_chat::Key peer(raw,LT_MacCryptoKeyFree);auto der=lt_chat::exportPublic(peer.get());std::string identity="LT3-"+std::string(64,'b');auto bytes=(const uint8_t*)identity.data();
 LT_ICFileKeys *keys=(LT_ICFileKeys*)1;assert(LT_ICProvidersFileKeys(providers,bytes,68,der.data(),uint32_t(der.size()),&keys)==LT_IC_NOT_READY&&!keys);
 std::string fingerprint=lt_chat::fingerprint(der);assert(!LT_ICProvidersConfirmPeer(providers,bytes,68,der.data(),uint32_t(der.size()),(const uint8_t*)fingerprint.data(),64));
 assert(!LT_ICProvidersFileKeys(providers,bytes,68,der.data(),uint32_t(der.size()),&keys));auto own=LT_ICFileOwnKey(keys);assert(own&&lt_chat::exportPublic(LT_ICFilePeerKey(keys))==der);
 uint8_t publicBytes[4096];uint32_t n=0;assert(!LT_ICProvidersPublicKey(providers,publicBytes,sizeof(publicBytes),&n));assert(lt_chat::exportPublic(own)==std::vector<uint8_t>(publicBytes,publicBytes+n));
 LT_ICFileKeys *second=(LT_ICFileKeys*)1;assert(LT_ICProvidersFileKeys(providers,bytes,68,der.data(),uint32_t(der.size()),&second)==LT_IC_BUSY&&!second);
 ListenerHost *host=[ListenerHost new];MessageCenter *engine=[MessageCenter new];engine.lt_runtime=[[LTIPRuntime alloc]initWithHost:host generation:1];
 int occupied=socket(AF_INET,SOCK_STREAM,0);assert(occupied>=0);sockaddr_in address{};address.sin_family=AF_INET;address.sin_addr.s_addr=htonl(INADDR_LOOPBACK);assert(!bind(occupied,(sockaddr*)&address,sizeof(address)));socklen_t size=sizeof(address);assert(!getsockname(occupied,(sockaddr*)&address,&size));uint16_t port=999;
 assert([engine lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:ntohs(address.sin_port) boundPort:&port]==LT_IC_BUSY&&!port&&engine.tcpSocket==-1);close(occupied);
 assert(![engine lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:0 boundPort:&port]&&port);uint16_t duplicate=999;assert([engine lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:0 boundPort:&duplicate]==LT_IC_BUSY&&!duplicate);
 assert((fcntl(engine.tcpSocket,F_GETFL,0)&O_NONBLOCK)&&(fcntl(engine.tcpSocket,F_GETFD,0)&FD_CLOEXEC));
 lt_files::CoreFileHost fileHost(7);
 {lt_files::Engine files(fileHost,"unused",identity,own,LT_ICFilePeerKey(keys),htonl(INADDR_LOOPBACK),port,0,-1,true,engine.tcpSocket);assert(files.supported());files.tick(0);
  int client=socket(AF_INET,SOCK_STREAM,0);assert(client>=0);address.sin_port=htons(port);assert(!connect(client,(sockaddr*)&address,sizeof(address)));
  pollfd p{client,POLLIN,0};assert(poll(&p,1,3000)>0);char b;assert(recv(client,&b,1,0)==0);close(client); // No authorized source offer: reject without disk data.
  fileHost.cancel();}
 assert(fcntl(engine.tcpSocket,F_GETFD,0)>=0); // File Engine borrowed, never closes original listener.
 LT_ICFileKeysFree(keys);assert(!LT_ICProvidersFileKeys(providers,bytes,68,der.data(),uint32_t(der.size()),&keys)&&LT_ICFileOwnKey(keys)==own);LT_ICFileKeysFree(keys);
 int oldFD=engine.tcpSocket;[engine shutdownServer];assert(engine.tcpSocket==-1&&fcntl(oldFD,F_GETFD,0)<0&&errno==EBADF);int proof=socket(AF_INET,SOCK_STREAM,0);assert(proof>=0&&connect(proof,(sockaddr*)&address,sizeof(address))<0&&errno==ECONNREFUSED);close(proof);
 MessageCenter *fresh=[MessageCenter new];fresh.lt_runtime=[[LTIPRuntime alloc]initWithHost:host generation:2];uint16_t rebound=0;
 assert(![fresh lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:port boundPort:&rebound]&&rebound==port);
 MessageCenter *contender=[MessageCenter new];contender.lt_runtime=[[LTIPRuntime alloc]initWithHost:host generation:3];uint16_t denied=999;
 assert([contender lt_bindTCPAddress:htonl(INADDR_LOOPBACK) port:port boundPort:&denied]==LT_IC_BUSY&&!denied);
 [contender shutdownServer];[fresh shutdownServer];LT_ICProvidersFree(providers);std::filesystem::remove_all(root);
 std::cout<<"PASS B5B1 original TCP bind/retry/exclusive ownership, pinned same-Store file key lease, single context, borrowed listener/no-offer rejection, cancel/join before listener/key release; loopback only\n";
}return 0;}
