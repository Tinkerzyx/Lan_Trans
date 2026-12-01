// Legacy Session adapter only. Original core links MacFiles.cpp without this file.
#include "MacFiles.h"
#include "MacSessionRuntime.h"
#include <arpa/inet.h>
#include <sys/socket.h>
namespace lt_files {
class SessionHost final:public Host {
 lt_session::Worker &worker;
public:
 explicit SessionHost(lt_session::Worker &w):worker(w){}
 bool stopping()const override{return worker.stop.load()!=0;}
 void fail()override{worker.stop=2;}
 uint64_t generation()const override{return worker.generation;}
 uint64_t nextTransfer()override{return worker.nextTransfer++;}
 bool loopbackOnly()const override{
#ifdef LANTRANS_CHAT_TEST
 return worker.options.testing;
#else
 return false;
#endif
 }
 bool sendDatagram(int fd,const uint8_t *p,uint32_t n,uint32_t address,uint16_t port)override{sockaddr_in to{};to.sin_family=AF_INET;to.sin_addr.s_addr=address;to.sin_port=htons(port);return sendto(fd,p,n,0,(sockaddr*)&to,sizeof(to))==n;}
 bool fileEvent(uint64_t id,uint32_t state,uint32_t direction,uint64_t total,uint64_t done,const uint8_t *name,uint32_t n,int32_t code,uint32_t attr)override{return worker.fileEvent(id,state,direction,total,done,name,n,code,attr);}
};
Engine::Engine(lt_session::Worker &w,const std::string &l,const std::string &p,const LT_CKey *o,const LT_CKey *t,uint32_t address,uint16_t port,uint16_t localPort,int udp,bool supported):Engine(std::make_unique<SessionHost>(w),l,p,o,t,address,port,localPort,udp,supported){}
}
