#include "Chat.h"
#include "CryptoBackend.h"
#include "IPDict.h"
#include "WirePacket.h"
#include <algorithm>
#include <cstring>
#include <deque>
#include <memory>
#include <new>
#include <string>
#include <vector>
namespace {
using Bytes=std::vector<uint8_t>;
struct Secret {
 Bytes v;
 Secret()=default; explicit Secret(Bytes b):v(std::move(b)){}
 Secret(const Secret &s):v(s.v){} Secret(Secret &&)=default;
 Secret &operator=(Secret &&s) noexcept {if(!v.empty())lt_crypto::wipe(v.data(),static_cast<uint32_t>(v.size()));v=std::move(s.v);return *this;}
 ~Secret(){if(!v.empty())lt_crypto::wipe(v.data(),static_cast<uint32_t>(v.size()));}
};
struct Error {int32_t s;};
void need(bool b,int32_t s=LT_C_FORMAT){if(!b)throw Error{s};}
template<class F>int32_t guard(F f) noexcept {try{return f();}catch(const Error &e){return e.s;}catch(const std::bad_alloc &){return LT_C_MEMORY;}catch(...){return LT_C_CRYPTO;}}
void ok(int32_t s){if(s)throw Error{s};}
void ip(int32_t s){if(s)throw Error{s==LT_IP_MEMORY?LT_C_MEMORY:s==LT_IP_LIMIT?LT_C_LIMIT:LT_C_FORMAT};}
bool token(const uint8_t *p,uint32_t n){if(!p||n!=68||std::memcmp(p,"LT3-",4))return false;for(uint32_t i=4;i<68;++i)if(!((p[i]>='0'&&p[i]<='9')||(p[i]>='a'&&p[i]<='f')))return false;return true;}
bool same(const LT_DEndpoint &a,const LT_DEndpoint &b){return a.port==b.port&&!std::memcmp(a.address,b.address,4);}
using Dict=std::unique_ptr<LT_IPContainer,decltype(&LT_IPFree)>;
Dict dictionary(){LT_IPContainer *p=nullptr;ip(LT_IPCreate(LT_IP_DICT,&p));return Dict(p,LT_IPFree);}
void put(LT_IPContainer *d,const char *k,const uint8_t *p,uint32_t n){ip(LT_IPPutBytes(d,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),p,n));}
void number(LT_IPContainer *d,const char *k,int64_t n){ip(LT_IPPutInt(d,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),n));}
LT_IPBytes field(const LT_IPContainer *d,const char *k){uint32_t i=0;LT_IPBytes key={},v={};ip(LT_IPFind(d,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),&i));ip(LT_IPEntry(d,i,&key,&v));return v;}
int64_t integer(const LT_IPContainer *d,const char *k){uint32_t i=0;int64_t n=0;ip(LT_IPFind(d,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),&i));ip(LT_IPInt(d,i,&n));return n;}
Secret pack(const LT_IPContainer *d){uint32_t n=0;ip(LT_IPPack(d,LT_IP_FRAME,nullptr,0,&n));Secret b{Bytes(n)};ip(LT_IPPack(d,LT_IP_FRAME,b.v.data(),n,&n));return b;}
struct Event {uint32_t kind,packet;Secret data;};
struct Pending {uint32_t packet,attempts;uint64_t started;Secret wire;};
struct Recent {uint32_t packet;uint64_t time;Secret signedFrame;};
}
struct LT_Chat {
 std::string local,peer,host;LT_DEndpoint endpoint={};const LT_CKey *own=nullptr,*trusted=nullptr;uint32_t next=0;
 std::vector<Pending> pending;std::vector<Recent> recent;std::vector<Event> events;LT_ChatStats stats={};
};
namespace {
void timeOK(const LT_Chat *c,uint64_t now){need(c,LT_C_ARGUMENT);need(now>=c->stats.clock_ms,LT_C_ARGUMENT);}
void room(const LT_Chat *c,uint32_t n){need(c->events.size()+n<=LT_CHAT_EVENTS,LT_C_LIMIT);}
uint32_t packet(LT_Chat *c){need(c->next&&c->next<=INT32_MAX,LT_C_LIMIT);return c->next++;}
void enqueue(LT_Chat *c,uint32_t kind,uint32_t pkt,Bytes b={}){c->events.push_back(Event{kind,pkt,Secret(std::move(b))});}
Bytes receipt(LT_Chat *c,uint32_t pkt){auto text="1:"+std::to_string(packet(c))+":"+c->local+":"+c->host+":33:"+std::to_string(pkt);Bytes b(text.begin(),text.end());b.push_back(0);return b;}
void expire(LT_Chat *c,uint64_t now){while(!c->recent.empty()&&now-c->recent.front().time>=600000)c->recent.erase(c->recent.begin());}
}
extern "C" int32_t LT_ChatValidText(const uint8_t *p,uint32_t n){
 if((!p&&n)||n>LT_CHAT_BODY)return LT_C_ARGUMENT;
 for(uint32_t i=0;i<n;){uint8_t a=p[i++];if(!a)return LT_C_FORMAT;if(a<128)continue;uint32_t count=0,code=0,min=0;
  if(a>=0xc2&&a<=0xdf){count=1;code=a&31;min=0x80;}else if(a>=0xe0&&a<=0xef){count=2;code=a&15;min=0x800;}else if(a>=0xf0&&a<=0xf4){count=3;code=a&7;min=0x10000;}else return LT_C_FORMAT;
  if(count>n-i)return LT_C_FORMAT;while(count--){uint8_t b=p[i++];if((b&0xc0)!=0x80)return LT_C_FORMAT;code=(code<<6)|(b&63);}if(code<min||code>0x10ffff||(code>=0xd800&&code<=0xdfff))return LT_C_FORMAT;
 }return LT_C_OK;
}
extern "C" int32_t LT_ChatCreate(const uint8_t *local,uint32_t ln,const uint8_t *peer,uint32_t pn,const uint8_t *host,uint32_t hn,const LT_DEndpoint *ep,const LT_CKey *own,const LT_CKey *trusted,uint32_t start,uint64_t now,LT_Chat **out){
 if(out)*out=nullptr;return guard([&](){need(out&&own&&trusted&&ep&&ep->port&&ep->address[0]&&ep->address[0]<224&&start&&start<=INT32_MAX,LT_C_ARGUMENT);need(token(local,ln)&&token(peer,pn)&&std::memcmp(local,peer,68)&&hn&&hn<=256&&LT_ChatValidText(host,hn)==0,LT_C_ARGUMENT);
  for(uint32_t i=0;i<hn;++i)need(host[i]!=':'&&host[i]>=32,LT_C_ARGUMENT);
  auto c=std::make_unique<LT_Chat>();c->local.assign(reinterpret_cast<const char *>(local),ln);c->peer.assign(reinterpret_cast<const char *>(peer),pn);c->host.assign(reinterpret_cast<const char *>(host),hn);c->endpoint=*ep;c->own=own;c->trusted=trusted;c->next=start;c->stats.clock_ms=now;c->pending.reserve(LT_CHAT_PENDING);c->recent.reserve(LT_CHAT_RECENT);c->events.reserve(LT_CHAT_EVENTS);*out=c.release();return int32_t(LT_C_OK);
 });
}
extern "C" void LT_ChatFree(LT_Chat *c){delete c;}
extern "C" int32_t LT_ChatSend(LT_Chat *c,const uint8_t *body,uint32_t n,uint64_t now,uint32_t *pkt){
 if(pkt)*pkt=0;return guard([&](){timeOK(c,now);need(pkt,LT_C_ARGUMENT);ok(LT_ChatValidText(body,n));need(c->pending.size()<LT_CHAT_PENDING,LT_C_LIMIT);room(c,2);need(c->next<=INT32_MAX&&c->next,LT_C_LIMIT);const auto id=c->next;
  auto d=dictionary();number(d.get(),"VER",3);number(d.get(),"PKT",id);put(d.get(),"UID",reinterpret_cast<const uint8_t *>(c->local.data()),68);put(d.get(),"HID",reinterpret_cast<const uint8_t *>(c->host.data()),static_cast<uint32_t>(c->host.size()));number(d.get(),"CMD",0x20);number(d.get(),"FLG",0xc00100);put(d.get(),"BODY",body,n);
  auto plain=pack(d.get());uint32_t size=0;ok(LT_CSeal(c->own,c->trusted,plain.v.data(),static_cast<uint32_t>(plain.v.size()),nullptr,0,&size));Bytes wire(size);ok(LT_CSeal(c->own,c->trusted,plain.v.data(),static_cast<uint32_t>(plain.v.size()),wire.data(),size,&size));
  c->pending.push_back(Pending{id,1,now,Secret(wire)});enqueue(c,LT_CHAT_SEND,id,std::move(wire));enqueue(c,LT_CHAT_PENDING_EVENT,id);++c->next;c->stats.clock_ms=now;*pkt=id;return int32_t(LT_C_OK);
 });
}
extern "C" int32_t LT_ChatReceive(LT_Chat *c,const uint8_t *p,uint32_t n,const LT_DEndpoint *source,uint64_t now){
 return LT_ChatReceiveEx(c,p,n,source,now,nullptr);
}
extern "C" int32_t LT_ChatReceiveEx(LT_Chat *c,const uint8_t *p,uint32_t n,const LT_DEndpoint *source,uint64_t now,uint32_t *outcome){
 uint32_t why=LT_CHAT_RX_ARGUMENT;
 const auto status=guard([&](){timeOK(c,now);need(p&&source&&n,LT_C_ARGUMENT);why=LT_CHAT_RX_LIMIT;need(n<=LT_C_MAX_FRAME,LT_C_LIMIT);why=LT_CHAT_RX_SOURCE;need(same(*source,c->endpoint),LT_C_ARGUMENT);
  if(n>=4&&!std::memcmp(p,"IP2:",4)){
   why=LT_CHAT_RX_AUTH_FAILURE;Secret signedFrame{Bytes(LT_C_MAX_FRAME)};uint32_t used=0;ok(LT_COpen(c->own,c->trusted,p,n,signedFrame.v.data(),LT_C_MAX_FRAME,&used));signedFrame.v.resize(used);
   why=LT_CHAT_RX_SEMANTIC;LT_IPContainer *raw=nullptr;uint32_t consumed=0;ip(LT_IPParse(signedFrame.v.data(),used,LT_IP_FRAME,&raw,&consumed));Dict d(raw,LT_IPFree);need(consumed==used);
   need(integer(d.get(),"VER")==3&&integer(d.get(),"CMD")==0x20);const auto id=integer(d.get(),"PKT");need(id>0&&id<=INT32_MAX);const auto flags=integer(d.get(),"FLG");need((flags&0xc00100)==0xc00100&&(flags&~int64_t(0x1c00100))==0,LT_C_UNSUPPORTED);
   const auto uid=field(d.get(),"UID"),host=field(d.get(),"HID"),body=field(d.get(),"BODY");why=LT_CHAT_RX_IDENTITY;need(uid.length==68&&!std::memcmp(uid.data,c->peer.data(),68));why=LT_CHAT_RX_SEMANTIC;need(host.length&&host.length<=256&&!LT_ChatValidText(host.data,host.length));why=LT_CHAT_RX_TEXT;ok(LT_ChatValidText(body.data,body.length));why=LT_CHAT_RX_SEMANTIC;
   // Exact initial text subset; optional Windows profile fields are bounded.
   uint32_t count=0;ip(LT_IPCount(d.get(),&count));
   for(uint32_t i=0;i<count;++i){LT_IPBytes k={},v={};ip(LT_IPEntry(d.get(),i,&k,&v));bool known=false;
    for(const char *name:{"VER","PKT","UID","HID","CMD","FLG","BODY","DATE","CVER","GRP","NCK","STAT","EXST","PUBE","PUBN","EF","EC","SIGN"})if(k.length==std::strlen(name)&&!std::memcmp(k.data,name,k.length)){known=true;break;}
    need(known,LT_C_UNSUPPORTED);if(k.length!=4||std::memcmp(k.data,"BODY",4))need(v.length<=256,LT_C_LIMIT);
   }
   why=LT_CHAT_RX_LIMIT;room(c,2);expire(c,now);auto previous=std::find_if(c->recent.begin(),c->recent.end(),[&](const Recent &r){return r.packet==static_cast<uint32_t>(id);});
   if(previous!=c->recent.end()){if(previous->signedFrame.v!=signedFrame.v){++c->stats.conflicts;why=LT_CHAT_RX_CONFLICT;throw Error{LT_C_FORMAT};}enqueue(c,LT_CHAT_SEND,static_cast<uint32_t>(id),receipt(c,static_cast<uint32_t>(id)));++c->stats.duplicates;why=LT_CHAT_RX_DUPLICATE;}
   else {need(c->recent.size()<LT_CHAT_RECENT,LT_C_LIMIT);auto ack=receipt(c,static_cast<uint32_t>(id));Bytes text;if(body.length)text.assign(body.data,body.data+body.length);c->recent.push_back(Recent{static_cast<uint32_t>(id),now,std::move(signedFrame)});enqueue(c,LT_CHAT_INCOMING,static_cast<uint32_t>(id),std::move(text));enqueue(c,LT_CHAT_SEND,static_cast<uint32_t>(id),std::move(ack));++c->stats.received;why=LT_CHAT_RX_MESSAGE;}
  }else{
   why=LT_CHAT_RX_RECEIPT_INVALID;LT_WirePacket v={};need(!LT_WireParseV1(p,n,&v));need(v.command==0x21);why=LT_CHAT_RX_IDENTITY;need(v.user.length==68&&!std::memcmp(p+v.user.offset,c->peer.data(),68));why=LT_CHAT_RX_RECEIPT_INVALID;need(v.body.length&&v.body.length<=10);uint64_t id=0;for(uint32_t i=0;i<v.body.length;++i){auto ch=p[v.body.offset+i];need(ch>='0'&&ch<='9');id=id*10+(ch-'0');}need(id&&id<=INT32_MAX);
   auto pending=std::find_if(c->pending.begin(),c->pending.end(),[&](const Pending &s){return s.packet==id;});why=LT_CHAT_RX_RECEIPT_UNKNOWN_OR_LATE;need(pending!=c->pending.end()&&now-pending->started<10000,LT_C_ARGUMENT);why=LT_CHAT_RX_LIMIT;room(c,1);enqueue(c,LT_CHAT_DELIVERED,static_cast<uint32_t>(id));c->pending.erase(pending);++c->stats.delivered;why=LT_CHAT_RX_RECEIPT;
  }
  c->stats.clock_ms=now;return int32_t(LT_C_OK);
 });if(status&&c)++c->stats.rejected;if(status==LT_C_MEMORY)why=LT_CHAT_RX_INTERNAL;if(outcome)*outcome=why;return status;
}
extern "C" int32_t LT_ChatTick(LT_Chat *c,uint64_t now){return guard([&](){timeOK(c,now);room(c,static_cast<uint32_t>(c->pending.size()));expire(c,now);for(auto it=c->pending.begin();it!=c->pending.end();){const auto age=now-it->started;if(age>=10000){enqueue(c,LT_CHAT_FAILED,it->packet);it=c->pending.erase(it);++c->stats.timeouts;}else {const uint64_t due[]={0,1000,3000,7000};if(it->attempts<4&&age>=due[it->attempts]){enqueue(c,LT_CHAT_SEND,it->packet,it->wire.v);do{++it->attempts;}while(it->attempts<4&&age>=due[it->attempts]);}++it;}}c->stats.clock_ms=now;return int32_t(LT_C_OK);});}
extern "C" int32_t LT_ChatPeek(const LT_Chat *c,LT_ChatEvent *e,uint8_t *p,uint32_t cap,uint32_t *n){if(e)*e={};if(n)*n=0;if(p)lt_crypto::wipe(p,std::min<uint32_t>(cap,LT_C_MAX_FRAME));return guard([&](){need(c&&e&&n&&(!cap||p),LT_C_ARGUMENT);need(!c->events.empty(),LT_C_ARGUMENT);const auto &v=c->events.front();*n=static_cast<uint32_t>(v.data.v.size());if(p||cap)need(cap>=*n,LT_C_BUFFER);*e={v.kind,v.packet,*n};if(p&&*n)std::memcpy(p,v.data.v.data(),*n);return int32_t(LT_C_OK);});}
extern "C" int32_t LT_ChatConsume(LT_Chat *c){if(!c||c->events.empty())return LT_C_ARGUMENT;c->events.erase(c->events.begin());return LT_C_OK;}
extern "C" int32_t LT_ChatStatus(const LT_Chat *c,LT_ChatStats *out){if(out)*out={};if(!c||!out)return LT_C_ARGUMENT;*out=c->stats;out->pending=static_cast<uint32_t>(c->pending.size());out->recent=static_cast<uint32_t>(c->recent.size());out->events=static_cast<uint32_t>(c->events.size());return LT_C_OK;}

extern "C" int32_t LT_ChatPendingUntil(const LT_Chat *c,uint32_t packet,uint64_t *until){
 if(until)*until=0;if(!c||!until)return LT_C_ARGUMENT;
 const auto found=std::find_if(c->pending.begin(),c->pending.end(),[&](const Pending &p){return p.packet==packet;});
 if(found==c->pending.end())return LT_C_ARGUMENT;
 if(found->started>UINT64_MAX-10000)return LT_C_LIMIT;
 const uint64_t deadline=found->started+10000;if(c->stats.clock_ms>=deadline)return LT_C_ARGUMENT;
 *until=deadline;return LT_C_OK;
}
