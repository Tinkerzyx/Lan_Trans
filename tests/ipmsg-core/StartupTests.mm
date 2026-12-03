#include "CoreTesting.h"
#include <arpa/inet.h>
#include <sys/socket.h>
#include <unistd.h>
#include <cassert>
#include <chrono>
#include <cstring>
#include <filesystem>
#include <iostream>
#include <string>
#include <thread>
#include <vector>
static LT_ICState state(LT_IPCore *c){LT_ICState s{};assert(!LT_ICGetState(c,&s));assert(s.struct_size==24&&!s.reserved);return s;}
struct Port {
 int fd;uint16_t port;
 Port(){fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);sockaddr_in a{};a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(INADDR_LOOPBACK);assert(!bind(fd,(sockaddr*)&a,sizeof(a)));socklen_t n=sizeof(a);assert(!getsockname(fd,(sockaddr*)&a,&n));port=ntohs(a.sin_port);}
 void release(){if(fd>=0){close(fd);fd=-1;}}~Port(){release();}
};
static void canBind(uint16_t port){int fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);sockaddr_in a{};a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(INADDR_LOOPBACK);a.sin_port=htons(port);assert(!bind(fd,(sockaddr*)&a,sizeof(a)));close(fd);}
static LT_IPCore *prepared(const std::string &p){LT_IPCore *c=nullptr;assert(!LT_ICCreate(&c));assert(!LT_ICTestPrepare(c,(const uint8_t*)p.data(),uint32_t(p.size())));assert(state(c).state==LT_IC_STATE_PREPARED);return c;}
static void failedEvent(LT_IPCore *c){LT_ICEvent2 e{};uint32_t n=0;assert(LT_ICRead2(c,&e,nullptr,0,&n)==LT_IC_BUFFER);std::vector<uint8_t> b(n);assert(!LT_ICRead2(c,&e,b.data(),n,&n));assert(std::string((char*)b.data(),e.code_length)=="transport_start_failed"&&e.status==LT_IC_ERROR);}
int main(){
 char temp[]="/tmp/lantrans-startup.XXXXXX";assert(mkdtemp(temp));char *canonical=realpath(temp,nullptr);assert(canonical);std::string root(canonical);free(canonical);
 LT_ICState cleared;memset(&cleared,0x5a,sizeof(cleared));assert(LT_ICGetState(nullptr,&cleared)==LT_IC_ARGUMENT);LT_ICState zero{};assert(!memcmp(&cleared,&zero,sizeof(zero)));
 auto c=prepared(root+"/retry");Port occupied;auto before=state(c);assert(!LT_ICTestEnableStart(c,occupied.port,0));
 assert(LT_ICStart(c)==LT_IC_BUSY);auto blocked=state(c);assert(blocked.state==LT_IC_STATE_PREPARED&&blocked.last_start_error==LT_IC_BUSY&&!blocked.bound_port&&blocked.generation==before.generation);
 occupied.release();assert(!LT_ICStart(c));auto running=state(c);assert(running.state==LT_IC_STATE_RUNNING&&running.bound_port==occupied.port&&!running.last_start_error);
 // Concurrent duplicate Start/query cannot publish a second listener or reset state.
 std::vector<std::thread> readers;for(int i=0;i<8;i++)readers.emplace_back([&]{for(int j=0;j<20;j++){assert(LT_ICStart(c)==LT_IC_BUSY);auto s=state(c);assert(s.state==LT_IC_STATE_RUNNING&&s.bound_port==running.bound_port);}});for(auto &t:readers)t.join();
 auto begin=std::chrono::steady_clock::now();assert(!LT_ICStop(c));assert(std::chrono::steady_clock::now()-begin<std::chrono::seconds(5));auto stopped=state(c);assert(stopped.state==LT_IC_STATE_STOPPED&&!stopped.bound_port&&stopped.generation>running.generation);assert(!LT_ICStop(c)&&state(c).generation==stopped.generation);assert(LT_ICStart(c)==LT_IC_NOT_READY);canBind(running.bound_port);LT_ICFree(c);
 // Real runtime capacity rejection, not simulated success/failure of networking.
 for(uint32_t exhaust=1;exhaust<=2;exhaust++){
  Port selected;uint16_t port=selected.port;selected.release();c=prepared(root+"/failure"+std::to_string(exhaust));assert(!LT_ICTestEnableStart(c,port,exhaust));begin=std::chrono::steady_clock::now();assert(LT_ICStart(c)==LT_IC_ERROR);assert(std::chrono::steady_clock::now()-begin<std::chrono::seconds(5));auto failed=state(c);assert(failed.state==LT_IC_STATE_FAILED&&failed.last_start_error==LT_IC_ERROR&&!failed.bound_port);failedEvent(c);canBind(port);assert(LT_ICStart(c)==LT_IC_NOT_READY);
  // Failed transaction released the process Store owner before handle Free.
  auto next=prepared(root+"/next"+std::to_string(exhaust));assert(!LT_ICTestEnableStart(next,0,0)&&!LT_ICStart(next));assert(state(next).state==LT_IC_STATE_RUNNING);LT_ICFree(next);assert(!LT_ICStop(c)&&state(c).state==LT_IC_STATE_STOPPED);
  LT_ICEvent stoppedEvent{};uint8_t stoppedText[32];uint32_t stoppedLength=0;assert(!LT_ICRead(c,&stoppedEvent,stoppedText,sizeof(stoppedText),&stoppedLength)&&stoppedEvent.kind==LT_IC_STOPPED);LT_ICFree(c);
 }
 c=prepared(root+"/capacity");for(unsigned i=0;i<127;i++)assert(LT_ICStart(c)==LT_IC_NOT_READY);assert(!LT_ICTestEnableStart(c,0,0));assert(LT_ICStart(c)==LT_IC_LIMIT&&state(c).state==LT_IC_STATE_PREPARED&&!state(c).bound_port);LT_ICFree(c);
 std::filesystem::remove_all(root);std::cout<<"PASS C2 startup: occupied-port retry, public Start/state, concurrent duplicate rejection, Stop barrier, timer/worker capacity rollback, Store owner release and event-capacity gate; loopback only\n";
}
