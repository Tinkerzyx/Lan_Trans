#ifndef LANTRANS_MAC_SESSION_RUNTIME_H
#define LANTRANS_MAC_SESSION_RUNTIME_H
#include "MacSessionInternal.h"
#include "../../shared/engine/CryptoBackend.h"
#include <atomic>
#include <condition_variable>
#include <deque>
#include <memory>
#include <mutex>
#include <vector>
namespace lt_session {
struct Command {
 enum Kind { Send, Accept, Reject, Note, FileOffer, FileSave, FileCancel, FileReject, ImageOffer } kind;
 uint64_t request=0;uint32_t note=0;std::vector<uint8_t> bytes;
 ~Command(){if(!bytes.empty())lt_crypto::wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));}
 Command(Kind k):kind(k){} Command(Command &&)=default;
 Command &operator=(Command &&s) noexcept {if(!bytes.empty())lt_crypto::wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));kind=s.kind;request=s.request;note=s.note;bytes=std::move(s.bytes);return *this;}
 Command(const Command &)=delete;Command &operator=(const Command &)=delete;
};
struct Event {
 LT_MSEvent info={};std::vector<uint8_t> bytes;
 ~Event(){if(!bytes.empty())lt_crypto::wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));}
 Event()=default;Event(Event &&)=default;Event &operator=(Event &&)=default;
 Event(const Event &)=delete;Event &operator=(const Event &)=delete;
};
struct Worker {
 Options options;std::string target;
 mutable std::mutex mutex;std::condition_variable wake;
 std::deque<Command> commands;std::deque<Event> events;
 size_t commandBytes=0,eventBytes=0;
 bool shutdown=false,connecting=false;
 std::atomic<uint32_t> stop{0}; // 0 run, 1 manual, 2 cancel, 3 EOF
 LT_MSSnapshot snapshot={};uint64_t generation=0,nextSequence=1,nextRequest=1,nextTransfer=1;
 uint8_t peer[68]={},name[256]={};uint32_t nameLength=0;
 explicit Worker(const Options &o):options(o){}
 bool emit(uint32_t kind,const uint8_t *p=nullptr,uint32_t n=0,uint32_t packet=0,uint64_t request=0,int32_t code=0);
 bool fileEvent(uint64_t id,uint32_t state,uint32_t direction,uint64_t total,uint64_t done,const uint8_t *name,uint32_t length,int32_t code=0,uint32_t attribute=0);
 void sync(const lt_chat::ChatReport &);
 bool take(Command &);
 void loop();
};
void run(Worker &,lt_chat::ChatReport &,uint64_t start);
}
#endif
