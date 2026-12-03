#import <Cocoa/Cocoa.h>
#include "CoreTesting.h"
#include "platform/macos/ChatStore.h"
#include "shared/engine/Chat.h"
#include <array>
#include <vector>
#include <string>
#include <cstring>
#include <memory>
#include <filesystem>
#include <iostream>
static void check(bool ok,const char *why){if(!ok){std::cerr<<"FAIL "<<why<<'\n';std::exit(1);}}
using Bytes=std::vector<uint8_t>;
static const uint8_t *span(const std::string &s){return reinterpret_cast<const uint8_t *>(s.data());}
static std::string token(char ch){return "LT3-"+std::string(64,ch);}
static LT_IPCore *prepare(const std::string &path){LT_IPCore *p=nullptr;check(!LT_ICCreate(&p)&&!LT_ICTestPrepare(p,span(path),static_cast<uint32_t>(path.size())),"Test-only existing Store Prepare");return p;}
static Bytes publicKey(LT_IPCore *p){uint32_t n=0;check(LT_ICCopyPublicKey(p,nullptr,0,&n)==LT_IC_BUFFER,"Own public capacity query through control owner");Bytes b(n);check(!LT_ICCopyPublicKey(p,b.data(),n,&n),"Own public copy");return b;}
static lt_chat::Key generate(){LT_CKey *p=nullptr;check(!LT_MacCryptoKeyGenerate(&p),"Ephemeral fixture key");return lt_chat::Key(p,LT_MacCryptoKeyFree);}
static LT_ICPeerOffer offer(LT_IPCore *p,const std::string &peer,const Bytes &der,std::array<uint8_t,4> address,uint16_t port){LT_ICPeerOffer o{};check(!LT_ICOfferPeer(p,span(peer),68,der.data(),static_cast<uint32_t>(der.size()),address.data(),4,port,&o),"Public peer offer");check(o.struct_size==160&&!o.reserved&&o.ticket&&!memcmp(o.peer,peer.data(),68),"Fixed snapshot fields");return o;}
static void confirm(LT_IPCore *p,const LT_ICPeerOffer &o){check(!LT_ICConfirmPeer(p,o.peer,68,o.ticket,o.fingerprint,64),"Explicit exact ticket/fingerprint confirmation");}
static Bytes take(LT_IPCore *p,LT_ICPeerOffer *peer){Bytes b(60000);uint32_t n=0;auto status=LT_ICTestOutput(p,peer,b.data(),60000,&n);if(status==LT_IC_EMPTY)return {};check(!status,"Take one unsent packet");b.resize(n);return b;}
static void discardEvents(LT_IPCore *p){for(;;){LT_ICEvent2 e{};uint32_t n=0;Bytes b(65536);auto status=LT_ICRead2(p,&e,b.data(),65536,&n);if(status==LT_IC_EMPTY)break;check(!status&&!LT_ICPop2(p,e.generation,e.sequence),"Consume setup event");}}
int main(){@autoreleasepool{
 static_assert(sizeof(LT_ICPeerOffer)==160,"C ABI size");
 char scratch[]="/tmp/lantrans-peer-control.XXXXXX";check(mkdtemp(scratch),"Private test root");char *resolved=realpath(scratch,nullptr);check(resolved,"Canonical root");std::string root(resolved);free(resolved);auto path=root+"/store";
 LT_IPCore *core=prepare(path);discardEvents(core);auto own=publicKey(core);auto bKey=generate(),cKey=generate();auto bDer=lt_chat::exportPublic(bKey.get()),cDer=lt_chat::exportPublic(cKey.get());const auto b=token('b'),c=token('c');
 std::array<uint8_t,4> bOld{127,0,0,21},bIP{127,0,0,22},cIP{127,0,0,23};
 auto old=offer(core,b,bDer,bOld,4021),current=offer(core,b,bDer,bIP,4022);check(!old.known&&!current.known&&current.ticket!=old.ticket,"Pending endpoint replacement changes ticket");
 check(LT_ICConfirmPeer(core,old.peer,68,old.ticket,old.fingerprint,64)==LT_IC_NOT_READY,"Stale endpoint confirmation rejected");
 auto wrong=current;wrong.fingerprint[0]^=1;check(LT_ICConfirmPeer(core,wrong.peer,68,wrong.ticket,wrong.fingerprint,64)==LT_IC_ARGUMENT,"Wrong displayed fingerprint cannot activate");
 confirm(core,current);auto same=offer(core,b,bDer,bIP,4022);check(same.ticket==current.ticket&&same.known==1&&same.configured==1,"Same active offer is idempotent");
 LT_ICPeerOffer failure;memset(&failure,0xa5,sizeof(failure));check(LT_ICOfferPeer(core,span(b),68,bDer.data(),static_cast<uint32_t>(bDer.size()),bOld.data(),4,4021,&failure)==LT_IC_BUSY,"Active endpoint cannot silently migrate");LT_ICPeerOffer zero{};check(!memcmp(&failure,&zero,sizeof(zero)),"Failed offer clears entire snapshot");
 check(LT_ICOfferPeer(core,span(b),68,cDer.data(),static_cast<uint32_t>(cDer.size()),bIP.data(),4,4022,&failure)==LT_IC_ERROR,"Active key change cannot overwrite pin");
 auto cOffer=offer(core,c,cDer,cIP,4023);uint32_t pending=0,active=0;check(!LT_ICPeerCounts(core,&pending,&active)&&pending==1&&active==1,"Pending/configured counts");confirm(core,cOffer);
 check(LT_ICOfferPeer(core,span(token('d')),68,bDer.data(),static_cast<uint32_t>(bDer.size()),bIP.data(),4,4022,&failure)==LT_IC_BUSY,"Two identities cannot share one routed endpoint");
 const uint8_t body[]="queued text";check(!LT_ICSendTextTo(core,span(b),68,body,sizeof(body)-1)&&!LT_ICSendTextTo(core,span(c),68,body,sizeof(body)-1),"Public send queues two peers");
 LT_ICPeerOffer ownerA{},ownerB{};auto wireA=take(core,&ownerA),wireB=take(core,&ownerB);check(!wireA.empty()&&!wireB.empty()&&!memcmp(ownerA.peer,b.data(),68)&&!memcmp(ownerB.peer,c.data(),68)&&!memcmp(ownerA.ipv4,bIP.data(),4)&&!memcmp(ownerB.ipv4,cIP.data(),4),"Round-robin packets carry exact peer destinations");
 LT_CKey *ownRaw=nullptr;check(!LT_MacCryptoKeyImport(own.data(),static_cast<uint32_t>(own.size()),0,&ownRaw),"Own public import");lt_chat::Key ownPublic(ownRaw,LT_MacCryptoKeyFree);LT_DEndpoint local{{127,0,0,1},2425};LT_Chat *peerRaw=nullptr;auto localToken=token('a');check(!LT_ChatCreate(span(b),68,span(localToken),68,span("PEER"),4,&local,bKey.get(),ownPublic.get(),700,0,&peerRaw),"Existing synthetic peer state");std::unique_ptr<LT_Chat,decltype(&LT_ChatFree)> peer(peerRaw,LT_ChatFree);
 uint32_t packet=0;const uint8_t text[]="verified multi-peer body";check(!LT_ChatSend(peer.get(),text,sizeof(text)-1,0,&packet),"Peer seals test body");LT_ChatEvent event{};uint32_t n=0;Bytes inbound;
 while(!LT_ChatPeek(peer.get(),&event,nullptr,0,&n)){Bytes bytes(n);check(!LT_ChatPeek(peer.get(),&event,bytes.data(),n,&n),"Peer event copy");if(event.kind==LT_CHAT_SEND)inbound=bytes;LT_ChatConsume(peer.get());}
 check(!LT_ICTestDatagram(core,inbound.data(),static_cast<uint32_t>(inbound.size()),bIP.data(),4,4022),"Actual original entry through public prepared facade");LT_ICTestDrain();
 LT_ICEvent2 incoming{};Bytes payload(65536);check(!LT_ICRead2(core,&incoming,payload.data(),65536,&n)&&incoming.kind==LT_IC_MESSAGE&&incoming.status==LT_IC_OK&&incoming.peer_length==68&&!memcmp(payload.data()+incoming.code_length+incoming.text_length,b.data(),68),"Semantic verified text reaches real V2 facade with stable peer");check(!LT_ICPop2(core,incoming.generation,incoming.sequence),"Consume authenticated event");
 LT_ICPeerOffer ackOwner{};auto ack=take(core,&ackOwner);check(!ack.empty()&&!memcmp(ackOwner.peer,b.data(),68)&&!LT_ChatReceive(peer.get(),ack.data(),static_cast<uint32_t>(ack.size()),&local,1),"Queued receipt has correct destination and existing peer accepts it");
 // Receipt processing emits no wire packet and must remain possible while
 // the unsent queue is full, otherwise backpressure destroys a healthy peer.
 check(!LT_ChatReceive(peer.get(),wireA.data(),static_cast<uint32_t>(wireA.size()),&local,2),"Peer receives earlier queued local message");Bytes localReceipt;
 while(!LT_ChatPeek(peer.get(),&event,nullptr,0,&n)){Bytes bytes(n);check(!LT_ChatPeek(peer.get(),&event,bytes.data(),n,&n),"Receipt event");if(event.kind==LT_CHAT_SEND)localReceipt=bytes;LT_ChatConsume(peer.get());}
 check(!localReceipt.empty(),"Receipt for local pending packet");
 for(unsigned i=0;i<127;i++)check(!LT_ICTestDatagram(core,inbound.data(),static_cast<uint32_t>(inbound.size()),bIP.data(),4,4022),"Queue repeated receipts to output capacity");
 check(!LT_ICTestDatagram(core,localReceipt.data(),static_cast<uint32_t>(localReceipt.size()),bIP.data(),4,4022),"Incoming receipt does not require output reservation");LT_ICTestDrain();
 LT_ICEvent2 delivered{};check(!LT_ICRead2(core,&delivered,payload.data(),65536,&n)&&std::string(reinterpret_cast<char *>(payload.data()),delivered.code_length)=="chat_delivered","Backpressure must not close the peer or block delivery accounting");check(!LT_ICPop2(core,delivered.generation,delivered.sequence),"Consume delivery event");
 unsigned duplicates=0;while(!take(core,&ackOwner).empty())duplicates++;check(duplicates==127,"Receipt processing preserves already queued wire packets");
 std::vector<LT_ICPeerOffer> candidates;std::vector<std::string> ids;
 for(unsigned i=0;i<30;i++){std::string id="LT3-"+std::string(62,'d');id+="0123456789abcdef"[i>>4];id+="0123456789abcdef"[i&15];ids.push_back(id);candidates.push_back(offer(core,id,bDer,{127,0,1,static_cast<uint8_t>(i+1)},static_cast<uint16_t>(5000+i)));}
 auto extra=token('e');std::array<uint8_t,4> extraIP{127,0,2,1};check(LT_ICOfferPeer(core,span(extra),68,bDer.data(),static_cast<uint32_t>(bDer.size()),extraIP.data(),4,6000,&failure)==LT_IC_LIMIT,"Total 32 offers are bounded");
 for(unsigned i=0;i<6;i++)confirm(core,candidates[i]);check(LT_ICConfirmPeer(core,candidates[6].peer,68,candidates[6].ticket,candidates[6].fingerprint,64)==LT_IC_LIMIT,"Eight configured contexts are bounded before pin write");check(!LT_ICPeerCounts(core,&pending,&active)&&pending==24&&active==8,"Bounded snapshot counts");
 LT_ICPeerOffer view{};check(!LT_ICPeerAt(core,31,&view)&&LT_ICPeerAt(core,32,&failure)==LT_IC_EMPTY&&!memcmp(&failure,&zero,sizeof(zero)),"Indexed snapshot is fixed-size and empty clears output");
 std::vector<std::string> activeIds{b,c};activeIds.insert(activeIds.end(),ids.begin(),ids.begin()+6);unsigned accepted=0;
 for(unsigned i=0;i<200;i++){const auto &id=activeIds[i%8];auto status=LT_ICSendTextTo(core,span(id),68,body,sizeof(body)-1);if(status==LT_IC_LIMIT)break;check(!status,"Queue bounded load");accepted++;}
 check(accepted>0&&accepted<=128,"Aggregate output queue cannot multiply across peers");unsigned drained=0;LT_ICPeerOffer outputOwner{};while(!take(core,&outputOwner).empty())drained++;check(drained==accepted,"Every accepted unsent packet drained exactly once");check(!LT_ICSendTextTo(core,span(ids[0]),68,body,sizeof(body)-1),"Backpressure recovers after draining output");
 check(!LT_ICStop(core)&&LT_ICPeerCounts(core,&pending,&active)==LT_IC_NOT_READY&&!pending&&!active,"Stop clears registry before Store release");LT_ICFree(core);
 core=prepare(path);check(publicKey(core)==own,"Same Store key reused after whole registry Stop");auto remembered=offer(core,b,bDer,bOld,4021);check(remembered.ticket!=current.ticket && LT_ICConfirmPeer(core,current.peer,68,current.ticket,current.fingerprint,64)==LT_IC_NOT_READY,"Old-handle ticket cannot activate a new endpoint");check(remembered.known==1&&!remembered.configured&&LT_ICSendTextTo(core,span(b),68,body,sizeof(body)-1)==LT_IC_NOT_READY,"Known pin does not silently activate a new endpoint/session");auto unpinned=offer(core,ids[6],bDer,{127,0,1,7},5006);check(!unpinned.known,"Context limit did not persist an unconfirmed pin");LT_ICFree(core);std::filesystem::remove_all(root);
 std::cout<<"PASS B3B2A control: public ticket-bound offers/confirmation, endpoint/key conflicts, multi-peer V2 entry, round-robin destinations, total/active/global output bounds, Store reuse; no sockets\n";
}return 0;}
