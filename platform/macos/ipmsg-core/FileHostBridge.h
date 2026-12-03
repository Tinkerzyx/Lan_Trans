#pragma once
#include "../MacFiles.h"
#include <atomic>
#include <array>
#include <deque>
#include <mutex>
#include <stdexcept>
#include <time.h>
namespace lt_files {
inline uint64_t fileClockMilliseconds(){timespec t{};clock_gettime(CLOCK_MONOTONIC,&t);return uint64_t(t.tv_sec)*1000+uint64_t(t.tv_nsec)/1000000;}

struct CoreFileDatagram {std::vector<uint8_t> bytes;uint32_t address;uint16_t port;uint64_t expires;uint64_t transfer=0,epoch=0;uint32_t offer=0;};
struct CoreFileEvent {
 uint64_t generation,id,total,done;
 uint32_t state,direction,attribute;
 int32_t error;
 std::vector<uint8_t> name;
};
// Owns only metadata/cancellation. No listener, key, identity or Store ownership.
// Stop admission, destroy/join Engine, then destroy this host and its keys.
class CoreFileHost final:public Host {
 const uint64_t generation_;
 std::atomic<bool> closed{false};
 std::atomic<uint64_t> next{1};
 std::mutex mutex;
 std::deque<CoreFileEvent> events;
 std::array<uint32_t,DiagnosticCount> diagnosticCounts{};
 std::deque<Trace> traces;uint64_t traceDropped=0;
 uint64_t activeTransfer=0,offerEpoch=0;uint32_t activeOffer=0;bool offerValid=false;
 size_t bytes=0,wireBytes=0;
 std::deque<CoreFileDatagram> wires;
 bool current(uint64_t transfer,uint32_t offer,uint64_t epoch)const{return !closed&&(!epoch||(offerValid&&transfer==activeTransfer&&offer==activeOffer&&epoch==offerEpoch));}
 void prune(){for(auto it=wires.begin();it!=wires.end();)if(!current(it->transfer,it->offer,it->epoch)){wireBytes-=it->bytes.size();it=wires.erase(it);}else ++it;}
public:
 explicit CoreFileHost(uint64_t generation):generation_(generation){if(!generation)throw std::invalid_argument("file generation");}
 bool stopping()const override{return closed.load();}
 void fail()override{closed=true;}
 void cancel(){std::lock_guard<std::mutex> lock(mutex);closed=true;}
 uint64_t generation()const override{return generation_;}
 uint64_t nextTransfer()override{
  auto n=next.load();
  while(!stopping()&&n<(uint64_t(1)<<63)){if(next.compare_exchange_weak(n,n+1))return n;}
  fail();throw std::overflow_error("file transfer");
 }
 bool loopbackOnly()const override{return false;}
 bool sendDatagram(int,const uint8_t *p,uint32_t n,uint32_t address,uint16_t port)override{
  std::lock_guard<std::mutex> lock(mutex);if(closed)return false;
  if(!p||!n||n>60000||!port||wires.size()>=64||wireBytes+n>1024*1024){closed=true;return false;}
  uint64_t now=fileClockMilliseconds();
  CoreFileDatagram wire{{p,p+n},address,port,now+10000};wireBytes+=n;wires.push_back(std::move(wire));return true;
 }
 bool takeDatagram(CoreFileDatagram &out){std::lock_guard<std::mutex> lock(mutex);prune();if(closed||wires.empty())return false;out=std::move(wires.front());wires.pop_front();wireBytes-=out.bytes.size();return true;}
 bool sendOfferDatagram(int,const uint8_t *p,uint32_t n,uint32_t address,uint16_t port,uint64_t transfer,uint32_t offer)override{
  std::lock_guard<std::mutex> lock(mutex);prune();if(!offerValid||transfer!=activeTransfer||!offer||closed)return false;
  if(activeOffer&&activeOffer!=offer)return false;activeOffer=offer;
  if(!p||!n||n>60000||!port||wires.size()>=64||wireBytes+n>1024*1024){closed=true;return false;}
  CoreFileDatagram wire{{p,p+n},address,port,fileClockMilliseconds()+10000,transfer,offerEpoch,offer};wireBytes+=n;wires.push_back(std::move(wire));return true;
 }
 bool outboundCurrent(uint64_t transfer,uint32_t offer,uint64_t epoch){std::lock_guard<std::mutex> lock(mutex);return current(transfer,offer,epoch);}
 // Hold the same lock through bounded nonblocking send: terminal state cannot be
 // published between lease validation and that send. Never calls back to actor.
 template<class Send> bool sendCurrent(uint64_t transfer,uint32_t offer,uint64_t epoch,Send send){std::lock_guard<std::mutex> lock(mutex);if(!current(transfer,offer,epoch))return false;send();return true;}
 void diagnostic(uint32_t category)override{std::lock_guard<std::mutex> lock(mutex);if(!closed&&category<DiagnosticCount&&diagnosticCounts[category]!=UINT32_MAX)++diagnosticCounts[category];}
 void trace(const Trace &t)override{std::lock_guard<std::mutex> lock(mutex);if(t.category>=DiagnosticCount&&(t.category<101||t.category>108)&&t.category!=201&&t.category!=202&&t.category!=203)return;if(traces.size()==128){traces.pop_front();if(traceDropped!=UINT64_MAX)++traceDropped;}traces.push_back(t);}
 bool takeTrace(Trace &t,uint64_t &dropped){std::lock_guard<std::mutex> lock(mutex);dropped=traceDropped;if(traces.empty())return false;t=traces.front();traces.pop_front();return true;}
 std::array<uint32_t,DiagnosticCount> takeDiagnostics(){std::lock_guard<std::mutex> lock(mutex);auto out=diagnosticCounts;diagnosticCounts.fill(0);return out;}
 bool fileEvent(uint64_t id,uint32_t state,uint32_t direction,uint64_t total,uint64_t done,const uint8_t *name,uint32_t n,int32_t code,uint32_t attr)override{
  std::lock_guard<std::mutex> lock(mutex);
  if(closed)return false;
  if(n>256||(!name&&n)||(done>total&&!((attr&255)==2&&(total==0||(state==7&&(code==19||code==6)))))||!id||state<1||state>8||direction>1||events.size()>=128||bytes+n>32768){closed=true;return false;}
  if(direction==1&&state==1){if(offerEpoch==UINT64_MAX){closed=true;return false;}++offerEpoch;activeTransfer=id;activeOffer=0;offerValid=true;prune();}
  else if(direction==1&&id==activeTransfer&&state>=3){offerValid=false;prune();}
  CoreFileEvent event{generation_,id,total,done,state,direction,attr,code,{}};
  if(n)event.name.assign(name,name+n);bytes+=n;events.push_back(std::move(event));return true;
 }
 bool take(CoreFileEvent &out){std::lock_guard<std::mutex> lock(mutex);if(events.empty())return false;out=std::move(events.front());events.pop_front();bytes-=out.name.size();return true;}
};
}
