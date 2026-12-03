#pragma once
// Internal C++ stream boundary, not an on-wire format or public C ABI.
// Header decoding stays in the original Mac parser via its bounded C adapter.
#include "LanTransIPCore.h"
#include "../../../shared/engine/FileWire.h"
#include <algorithm>
#include <cstring>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>
namespace lt_directory {
// One owner/caller at a time. No sockets, keys, paths or filesystem writes.
class Stream {
public:
 enum State { Running, RootClosed, Complete, Failed, Cancelled };
 enum Kind { None, Enter, File, Body, Leave };
 struct Event {
  Kind kind=None;uint32_t consumed=0,depth=0;
  LT_ICDirectoryHeader header{};
  const uint8_t *body=nullptr; // Borrowed from this feed only, never retained.
  uint32_t bodyLength=0;
  uint64_t announced=0,completed=0,remaining=0;
 };
 static constexpr uint32_t MaxDepth=32,MaxFeed=65536;
 static constexpr uint64_t MaxNameMemory=64*1024*1024;
 static constexpr uint64_t MaxBytes=UINT64_C(64)*1024*1024*1024;
 explicit Stream(std::string root):root_(std::move(root)) {
  if(LT_FName((const uint8_t*)root_.data(),uint32_t(root_.size())))throw std::invalid_argument("directory root");
 }
 State state()const{return state_;}
 void cancel(){if(state_==Running||state_==RootClosed){state_=Cancelled;clear();}}
 int error()const{return error_;}
 uint64_t entries()const{return entries_;}
 int32_t finish(){if(state_==RootClosed){state_=Complete;return LT_IC_OK;}if(state_==Complete)return LT_IC_OK;return fail(14);}
 int32_t feed(const uint8_t *bytes,uint32_t length,Event &out) {
  out={};if((!bytes&&length)||length>MaxFeed)return reject(out);
  if(state_!=Running){if(!length&&state_==RootClosed)return LT_IC_OK;return reject(out);}
  try {
   if(remaining_){if(!length)return LT_IC_OK;uint32_t n=uint32_t(std::min<uint64_t>(length,remaining_));remaining_-=n;completed_+=n;
    out.kind=Body;out.consumed=n;out.body=bytes;out.bodyLength=n;out.header=current_;fill(out);return LT_IC_OK;}
   uint32_t at=0;
   while(at<length){
    size_t target=headerLength_?headerLength_:4;
    size_t n=std::min<size_t>(target-header_.size(),length-at);header_.insert(header_.end(),bytes+at,bytes+at+n);at+=uint32_t(n);
    if(!headerLength_&&header_.size()==4){uint32_t value=0;for(auto c:header_){uint32_t digit;if(c>='0'&&c<='9')digit=c-'0';else if(c>='a'&&c<='f')digit=c-'a'+10;else if(c>='A'&&c<='F')digit=c-'A'+10;else return reject(out);value=value*16+digit;}if(value<8||value>8192)return reject(out);headerLength_=value;}
    if(headerLength_&&header_.size()==headerLength_){
     LT_ICDirectoryHeader h{};if(LT_ICDirectoryHeaderRead(header_.data(),headerLength_,&h))return reject(out,13);
     std::string name((char*)h.name,h.name_length);
     if(stack_.empty()) {if(entries_||h.type!=2||name!=root_)return reject(out);}
     if(h.type!=3){if(!stack_.empty()){if(nameMemory_+name.size()+128>MaxNameMemory)return reject(out,20);if(!stack_.back().insert(name).second)return reject(out,16);nameMemory_+=name.size()+128;}++entries_;}
     if(h.type==2){if(stack_.size()==MaxDepth)return reject(out,15);stack_.emplace_back();out.kind=Enter;}
     else if(h.type==1){if(stack_.empty())return reject(out);if(h.size>MaxBytes-announced_)return reject(out,9);announced_+=h.size;remaining_=h.size;current_=h;out.kind=File;}
     else {if(stack_.empty())return reject(out);for(const auto &n:stack_.back())nameMemory_-=n.size()+128;stack_.pop_back();out.kind=Leave;if(stack_.empty()){if(at!=length)return reject(out);state_=RootClosed;}}
     header_.clear();headerLength_=0;out.consumed=at;out.header=h;fill(out);return LT_IC_OK;
    }
   }
   out.consumed=at;fill(out);return LT_IC_OK;
  }catch(...){out={};return reject(out,20);}
 }
private:
 std::string root_;State state_=Running;
 std::vector<std::set<std::string>> stack_;
 std::vector<uint8_t> header_;uint32_t headerLength_=0;uint64_t entries_=0,nameMemory_=0;int error_=0;
 uint64_t announced_=0,completed_=0,remaining_=0;
 LT_ICDirectoryHeader current_{};
 void clear(){stack_.clear();header_.clear();headerLength_=0;remaining_=0;current_={};}
 int32_t reject(Event &out,int reason=13){out={};return fail(reason);}
 int32_t fail(int reason=13){if(!error_)error_=reason;if(state_!=Cancelled)state_=Failed;clear();return LT_IC_NOT_READY;}
 void fill(Event &e)const{e.depth=uint32_t(stack_.size());e.announced=announced_;e.completed=completed_;e.remaining=remaining_;}
};
}
