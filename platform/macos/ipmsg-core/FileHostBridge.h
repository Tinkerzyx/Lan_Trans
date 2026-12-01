#pragma once
#include "../MacFiles.h"
#include <atomic>
#include <deque>
#include <mutex>
#include <stdexcept>
namespace lt_files {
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
 size_t bytes=0;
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
 bool fileEvent(uint64_t id,uint32_t state,uint32_t direction,uint64_t total,uint64_t done,const uint8_t *name,uint32_t n,int32_t code,uint32_t attr)override{
  std::lock_guard<std::mutex> lock(mutex);
  if(closed)return false;
  if(n>256||(!name&&n)||done>total||!id||state<1||state>8||direction>1||events.size()>=128||bytes+n>32768){closed=true;return false;}
  CoreFileEvent event{generation_,id,total,done,state,direction,attr,code,{}};
  if(n)event.name.assign(name,name+n);bytes+=n;events.push_back(std::move(event));return true;
 }
 bool take(CoreFileEvent &out){std::lock_guard<std::mutex> lock(mutex);if(events.empty())return false;out=std::move(events.front());events.pop_front();bytes-=out.name.size();return true;}
};
}
