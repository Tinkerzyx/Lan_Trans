#include "../../shared/engine/Chat.h"
#include "../../shared/engine/IPDict.h"
#include "../../platform/macos/MacCrypto.h"
#include <cstring>
#include <iostream>
#include <memory>
#include <string>
#include <vector>
using Bytes=std::vector<uint8_t>;
void check(bool b,const char *text){if(!b){std::cerr<<"FAIL chat: "<<text<<'\n';std::exit(1);}}
void ok(int32_t s){check(!s,"unexpected status");}
using Key=std::unique_ptr<LT_CKey,decltype(&LT_MacCryptoKeyFree)>;
using Chat=std::unique_ptr<LT_Chat,decltype(&LT_ChatFree)>;
std::string token(char c){return "LT3-"+std::string(64,c);}
Chat create(LT_CKey *a,LT_CKey *b,const std::string &local,const std::string &peer,uint32_t first=100){LT_DEndpoint ep={{127,0,0,1},12345};LT_Chat *p=nullptr;ok(LT_ChatCreate(reinterpret_cast<const uint8_t *>(local.data()),68,reinterpret_cast<const uint8_t *>(peer.data()),68,reinterpret_cast<const uint8_t *>("host"),4,&ep,a,b,first,0,&p));return Chat(p,LT_ChatFree);}
struct Event {LT_ChatEvent e;Bytes bytes;};
std::vector<Event> drain(LT_Chat *c){std::vector<Event> result;LT_ChatEvent e={};uint32_t n=0;while(!LT_ChatPeek(c,&e,nullptr,0,&n)){Bytes b(n);ok(LT_ChatPeek(c,&e,b.data(),n,&n));result.push_back({e,std::move(b)});ok(LT_ChatConsume(c));}return result;}
LT_ChatStats stats(LT_Chat *c){LT_ChatStats s={};ok(LT_ChatStatus(c,&s));return s;}
std::string ack(const std::string &peer,uint32_t id){auto s="1:77:"+peer+":host:33:"+std::to_string(id);s.push_back(0);return s;}
int main(){
 LT_CKey *ka=nullptr,*kb=nullptr;ok(LT_MacCryptoKeyGenerate(&ka));ok(LT_MacCryptoKeyGenerate(&kb));Key a(ka,LT_MacCryptoKeyFree),b(kb,LT_MacCryptoKeyFree);const auto ta=token('a'),tb=token('b');auto ca=create(ka,kb,ta,tb),cb=create(kb,ka,tb,ta);LT_DEndpoint source={{127,0,0,1},12345};
 const std::string text="中文 👋:第一行\n第二行";uint32_t pkt=0;ok(LT_ChatSend(ca.get(),reinterpret_cast<const uint8_t *>(text.data()),static_cast<uint32_t>(text.size()),0,&pkt));check(pkt==100,"packet allocator");
 auto events=drain(ca.get());check(events.size()==2&&events[0].e.kind==LT_CHAT_SEND&&events[1].e.kind==LT_CHAT_PENDING_EVENT,"send and pending events");const auto envelope=events[0].bytes;
 ok(LT_ChatReceive(cb.get(),envelope.data(),static_cast<uint32_t>(envelope.size()),&source,0));events=drain(cb.get());check(events.size()==2&&std::string(events[0].bytes.begin(),events[0].bytes.end())==text,"authenticated exact UTF8/LF delivery");const auto receipt=events[1].bytes;
 // A duplicate gets another receipt, no second display. Deliberately drop first.
 ok(LT_ChatReceive(cb.get(),envelope.data(),static_cast<uint32_t>(envelope.size()),&source,1));events=drain(cb.get());check(events.size()==1&&events[0].e.kind==LT_CHAT_SEND&&stats(cb.get()).duplicates==1,"duplicate receipt only");
 for(uint64_t now:{1000u,3000u,7000u}){ok(LT_ChatTick(ca.get(),now));events=drain(ca.get());check(events.size()==1&&events[0].bytes==envelope,"same cached envelope retried at 1/3/7 seconds");}
 auto wrong=source;wrong.port++;check(LT_ChatReceive(ca.get(),receipt.data(),static_cast<uint32_t>(receipt.size()),&wrong,7000)!=0&&stats(ca.get()).pending==1,"wrong endpoint cannot deliver");
 for(const auto &bad:{ack(ta,100),ack(tb,99),ack(tb,101)})check(LT_ChatReceive(ca.get(),reinterpret_cast<const uint8_t *>(bad.data()),static_cast<uint32_t>(bad.size()),&source,7000)!=0&&stats(ca.get()).pending==1,"wrong identity/old/unknown receipt");
 ok(LT_ChatReceive(ca.get(),receipt.data(),static_cast<uint32_t>(receipt.size()),&source,7000));check(stats(ca.get()).delivered==1&&!stats(ca.get()).pending,"matching decimal body receipt delivered");drain(ca.get());check(LT_ChatReceive(ca.get(),receipt.data(),static_cast<uint32_t>(receipt.size()),&source,7000)!=0,"old receipt cannot deliver again");
 ok(LT_ChatSend(ca.get(),reinterpret_cast<const uint8_t *>(text.data()),static_cast<uint32_t>(text.size()),7000,&pkt));drain(ca.get());ok(LT_ChatTick(ca.get(),17000));events=drain(ca.get());check(events.size()==1&&events[0].e.kind==LT_CHAT_FAILED&&stats(ca.get()).timeouts==1,"bounded timeout");
 check(LT_ChatTick(ca.get(),16999)==LT_C_ARGUMENT,"backwards time");const auto clock=stats(ca.get()).clock_ms;stats(ca.get());check(stats(ca.get()).clock_ms==clock,"reads do not advance state");
 check(LT_ChatValidText(reinterpret_cast<const uint8_t *>("\xc0\x80"),2)!=0&&LT_ChatValidText(reinterpret_cast<const uint8_t *>("a\0"),2)!=0,"invalid UTF8 and NUL");
 Bytes oversized(16385,'x');check(LT_ChatSend(ca.get(),oversized.data(),16385,17000,&pkt)!=0&&!pkt,"body limit");
 auto limited=create(ka,kb,ta,tb,INT32_MAX);ok(LT_ChatSend(limited.get(),nullptr,0,0,&pkt));drain(limited.get());check(pkt==INT32_MAX&&LT_ChatSend(limited.get(),nullptr,0,0,&pkt)==LT_C_LIMIT&&!pkt,"packet exhaustion stops");
 auto queue=create(ka,kb,ta,tb);for(unsigned i=0;i<64;++i){ok(LT_ChatSend(queue.get(),nullptr,0,0,&pkt));drain(queue.get());}check(LT_ChatSend(queue.get(),nullptr,0,0,&pkt)==LT_C_LIMIT&&!pkt&&stats(queue.get()).pending==64,"pending queue bounded");
 ok(LT_ChatTick(cb.get(),600001));check(!stats(cb.get()).recent,"ten minute dedup expiry");
 LT_ChatEvent e={};uint8_t out[4]={1,1,1,1};uint32_t used=99;check(LT_ChatPeek(nullptr,&e,out,4,&used)==LT_C_ARGUMENT&&!used&&!out[0],"failed read clears outputs");
 auto late=create(ka,kb,ta,tb);ok(LT_ChatSend(late.get(),nullptr,0,0,&pkt));drain(late.get());auto stale=ack(tb,pkt);check(LT_ChatReceive(late.get(),reinterpret_cast<const uint8_t *>(stale.data()),static_cast<uint32_t>(stale.size()),&source,10000)!=0&&!stats(late.get()).delivered,"late receipt cannot beat timeout without Tick");
 ok(LT_ChatTick(late.get(),3500));auto coalesced=drain(late.get());check(coalesced.size()==1,"missed retry deadlines coalesce");ok(LT_ChatTick(late.get(),3500));check(drain(late.get()).empty(),"same time cannot burst missed retries");
 auto overloaded=create(kb,ka,tb,ta);for(unsigned i=0;i<260;++i){const auto status=LT_ChatReceive(overloaded.get(),envelope.data(),static_cast<uint32_t>(envelope.size()),&source,0);check(!status||status==LT_C_LIMIT,"event capacity rejection classified");}check(stats(overloaded.get()).received==1&&stats(overloaded.get()).events<=256,"event queue bounded without duplicate display");
 LT_ChatEvent before={};uint32_t required=0;ok(LT_ChatPeek(overloaded.get(),&before,nullptr,0,&required));uint8_t tiny=0xcc;LT_ChatEvent shortEvent={};used=0;check(LT_ChatPeek(overloaded.get(),&shortEvent,&tiny,1,&used)==LT_C_BUFFER&&used==required&&!tiny&&!shortEvent.kind,"short event output cleared, required size reported");check(stats(overloaded.get()).events>0,"short read does not consume");
 uint32_t diagnostic=0;auto rx=create(kb,ka,tb,ta);auto other=source;other.port++;
 check(LT_ChatReceiveEx(rx.get(),envelope.data(),static_cast<uint32_t>(envelope.size()),&other,0,&diagnostic)==LT_C_ARGUMENT&&diagnostic==LT_CHAT_RX_SOURCE,"extended receive source diagnostic preserves legacy status");
 auto corrupt=envelope;corrupt.back()^=1;
 check(LT_ChatReceiveEx(rx.get(),corrupt.data(),static_cast<uint32_t>(corrupt.size()),&source,0,&diagnostic)!=0&&diagnostic==LT_CHAT_RX_AUTH_FAILURE&&!stats(rx.get()).events,"generic authentication failure produces no body event");
 ok(LT_ChatReceiveEx(rx.get(),envelope.data(),static_cast<uint32_t>(envelope.size()),&source,0,&diagnostic));check(diagnostic==LT_CHAT_RX_MESSAGE,"authenticated message classified");drain(rx.get());
 ok(LT_ChatReceiveEx(rx.get(),envelope.data(),static_cast<uint32_t>(envelope.size()),&source,1,&diagnostic));check(diagnostic==LT_CHAT_RX_DUPLICATE,"duplicate classified without rejection");
 auto unknown=ack(ta,1999999);check(LT_ChatReceiveEx(rx.get(),reinterpret_cast<const uint8_t *>(unknown.data()),static_cast<uint32_t>(unknown.size()),&source,1,&diagnostic)==LT_C_ARGUMENT&&diagnostic==LT_CHAT_RX_RECEIPT_UNKNOWN_OR_LATE,"unknown/late receipt classified");
 LT_ChatFree(nullptr);std::cout<<"PASS chat fake clock, exact cached retries, authenticated UTF8/LF, duplicate/receipt identity and endpoint matching, expiry, queue/packet/resource limits\n";
}
