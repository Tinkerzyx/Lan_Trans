#include "SessionTest.h"
#include <arpa/inet.h>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <thread>
#include <sys/socket.h>
#include <unistd.h>
void check(bool b,const char *why){if(!b){std::cerr<<"FAIL session lifecycle: "<<why<<'\n';std::exit(1);}}
uint16_t freePort(){int s=socket(AF_INET,SOCK_DGRAM,0);sockaddr_in ep={};ep.sin_family=AF_INET;ep.sin_addr.s_addr=htonl(INADDR_LOOPBACK);check(!bind(s,reinterpret_cast<sockaddr *>(&ep),sizeof(ep)),"test bind");socklen_t n=sizeof(ep);getsockname(s,reinterpret_cast<sockaddr *>(&ep),&n);close(s);return ntohs(ep.sin_port);}
void available(uint16_t port){int s=socket(AF_INET,SOCK_DGRAM,0);sockaddr_in ep={};ep.sin_family=AF_INET;ep.sin_addr.s_addr=htonl(INADDR_LOOPBACK);ep.sin_port=htons(port);check(!bind(s,reinterpret_cast<sockaddr *>(&ep),sizeof(ep)),"closed session released socket");close(s);}
void closed(LT_MSession *s){for(unsigned i=0;i<1000;++i){LT_MSEvent event={};uint32_t n=0;if(!LT_MSPeek(s,&event,nullptr,0,&n)){uint8_t out[60000];check(n<=60000,"event limit");check(!LT_MSPeek(s,&event,out,60000,&n),"copy event");auto seq=event.sequence;check(!LT_MSConsume(s,seq),"consume");if(event.kind==LT_MS_CLOSED){check(LT_MSConsume(s,seq)==LT_MS_ARGUMENT,"stale sequence cannot consume next event");return;}}std::this_thread::sleep_for(std::chrono::milliseconds(10));}check(false,"bounded close");}
int main(int argc,char **argv){
 check(argc==3,"report/store arguments");std::string token="LT3-"+std::string(64,'a');uint16_t port=freePort(),target=freePort();LT_MSession *s=nullptr;
 check(!LT_MSTestCreate(reinterpret_cast<const uint8_t *>(argv[1]),static_cast<uint32_t>(std::strlen(argv[1])),reinterpret_cast<const uint8_t *>(argv[2]),static_cast<uint32_t>(std::strlen(argv[2])),reinterpret_cast<const uint8_t *>(token.data()),68,port,target,0,&s),"create");
 uint64_t one=0,two=0,request=0;check(!LT_MSConnect(s,reinterpret_cast<const uint8_t *>("127.0.0.1"),9,&one),"connect");
 check(LT_MSConnect(s,reinterpret_cast<const uint8_t *>("127.0.0.1"),9,&two)==LT_MS_BUSY&&!two,"repeated connect");
 check(LT_MSSend(s,one,reinterpret_cast<const uint8_t *>("draft"),5,&request)==LT_MS_BUSY&&!request,"not ready send");
 check(!LT_MSDisconnect(s,one,0),"cancel during prepare");closed(s);available(port);
 check(!LT_MSConnect(s,reinterpret_cast<const uint8_t *>("127.0.0.1"),9,&two)&&two!=one,"new generation");check(LT_MSTrust(s,one,1)==LT_MS_BUSY,"old trust cannot apply to new connection");
 check(LT_MSDisconnect(s,one,0)==LT_MS_BUSY,"old disconnect cannot close new session");
 for(unsigned i=0;i<1000;++i){LT_MSSnapshot state={};check(!LT_MSStatus(s,&state),"snapshot");if(state.phase==3)break;std::this_thread::sleep_for(std::chrono::milliseconds(10));}
 const auto start=std::chrono::steady_clock::now();LT_MSFree(s);check(std::chrono::steady_clock::now()-start<std::chrono::milliseconds(200),"Free never blocks UI");
 bool released=false;for(unsigned i=0;i<100;++i){int probe=socket(AF_INET,SOCK_DGRAM,0);sockaddr_in ep={};ep.sin_family=AF_INET;ep.sin_addr.s_addr=htonl(INADDR_LOOPBACK);ep.sin_port=htons(port);released=!bind(probe,reinterpret_cast<sockaddr *>(&ep),sizeof(ep));close(probe);if(released)break;std::this_thread::sleep_for(std::chrono::milliseconds(10));}check(released,"active release closes port within one second");
 LT_MSFree(nullptr);std::cout<<"PASS session cancel/prepare, repeat connect, late trust/consume, generation ownership and bounded release/port cleanup\n";
}
