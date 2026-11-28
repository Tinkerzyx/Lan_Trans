#include "TestSupport.h"
#include "../../shared/engine/IPDict.h"
#include <algorithm>
using namespace discovery_test;
namespace {
void stateRules() {
    auto s=create(); auto a=event(2), b=event(3); auto self=event(1);
    check(LT_DReceive(s.get(),&self,0)==LT_D_IGNORED && !stats(s.get()).contacts,"exclude local ID");
    auto bad=a; bad.token[0]='?'; check(LT_DReceive(s.get(),&bad,0)==LT_D_INVALID,"invalid token");
    bad=a; bad.token[67]='A'; check(LT_DReceive(s.get(),&bad,0)==LT_D_INVALID,"lowercase identity required");
    bad=a; bad.name_length=257; check(LT_DReceive(s.get(),&bad,0)==LT_D_INVALID,"text bound");
    bad=a; bad.name[0]=0xff; check(LT_DReceive(s.get(),&bad,0)==LT_D_INVALID,"valid UTF-8 required");
    bad=a; bad.source.port=0; check(LT_DReceive(s.get(),&bad,0)==LT_D_INVALID,"invalid source");
    ok(LT_DReceive(s.get(),&a,100)); ok(LT_DReceive(s.get(),&b,100));
    check(stats(s.get()).contacts==2,"same name and same IP do not merge IDs");
    auto c=contact(s.get()); check(std::string(reinterpret_cast<char *>(c.device_id),71)=="device-"+token(2).substr(4),"stable ID mapping");
    check(drain(s.get()).size()==1,"same endpoint actions coalesce");
    ok(LT_DReceive(s.get(),&a,100)); check(drain(s.get()).empty(),"duplicate ENTRY no reply storm");
    a=event(2,1,30002,2,u8"改名"); ok(LT_DReceive(s.get(),&a,1100));
    c=contact(s.get()); check(c.profile.source.port==30002 && c.profile.name_length==6 && stats(s.get()).contacts==2,"update route/name retain contact");
    auto old=event(2,2); check(LT_DReceive(s.get(),&old,1100)==LT_D_IGNORED && contact(s.get()).online,"stale endpoint EXIT ignored");
    auto unknown=event(77,2); check(LT_DReceive(s.get(),&unknown,1100)==LT_D_IGNORED && stats(s.get()).contacts==2,"unknown EXIT creates nothing");
    a.mode=2; ok(LT_DReceive(s.get(),&a,1100)); check(!contact(s.get()).online,"current endpoint EXIT");
    a.mode=4; a.packet=3; ok(LT_DReceive(s.get(),&a,1200)); check(contact(s.get()).online,"NOTIFY restores presence");
    auto replies=drain(s.get()); check(std::any_of(replies.begin(),replies.end(),[](auto r){return r.mode==3 && r.endpoint.port==30002;}),"NOTIFY replies directly");
    a.mode=3; ok(LT_DReceive(s.get(),&a,1300)); check(drain(s.get()).size()==1,"ANSWER triggers challenge");
    ok(LT_DReceive(s.get(),&a,11299)); check(drain(s.get()).empty(),"challenge under ten seconds suppressed");
    ok(LT_DReceive(s.get(),&a,11300)); check(drain(s.get()).size()==1,"challenge exact boundary");
    ok(LT_DTick(s.get(),56299)); check(contact(s.get()).online,"lease at 44999ms"); drain(s.get());
    ok(LT_DTick(s.get(),56300)); check(!contact(s.get()).online,"lease expires at 45000ms");
    const auto seen=contact(s.get()).last_seen_ms;
    ok(LT_DRefresh(s.get(),60000)); ok(LT_DTick(s.get(),70000));
    check(!contact(s.get()).online && contact(s.get()).last_seen_ms==seen,"sends/ticks/snapshots cannot renew lease");
    check(LT_DReceive(s.get(),&a,69999)==LT_D_CLOCK && !contact(s.get()).online,"rollback receive no mutation");
    check(LT_DTick(s.get(),1)==LT_D_CLOCK && LT_DRefresh(s.get(),2)==LT_D_CLOCK,"rollback timers rejected");
    ok(LT_DReceive(s.get(),&a,70000)); check(contact(s.get()).online,"valid reentry after timeout");
}
void scheduling() {
    auto s=create(); ok(LT_DTick(s.get(),1499)); check(drain(s.get()).empty(),"no early initial discovery");
    ok(LT_DTick(s.get(),1500)); auto a=drain(s.get()); check(a.size()==1 && a[0].broadcast && a[0].mode==1,"initial 1500ms broadcast action");
    ok(LT_DTick(s.get(),1500)); check(drain(s.get()).empty(),"reentrant same-time tick no repeat");
    ok(LT_DTick(s.get(),11499)); check(drain(s.get()).empty(),"period boundary before due");
    ok(LT_DTick(s.get(),11500)); check(drain(s.get()).size()==1,"period ten seconds");
    ok(LT_DRefresh(s.get(),11501)); check(drain(s.get()).size()==1,"manual refresh immediate");
    for (uint32_t i=0;i<1000;++i) ok(LT_DRefresh(s.get(),11501));
    check(stats(s.get()).queued_actions==1,"repeated refresh bounded queue"); drain(s.get());
    ok(LT_DTick(s.get(),1000000)); check(drain(s.get()).size()==1,"late tick no catchup flood");
    auto end=create(UINT64_MAX-1499); ok(LT_DTick(end.get(),UINT64_MAX)); check(drain(end.get()).empty(),"overflow disables unschedulable timer");
    ok(LT_DRefresh(end.get(),UINT64_MAX)); check(drain(end.get()).size()==1,"terminal-clock manual refresh valid");
    ok(LT_DTick(end.get(),UINT64_MAX)); check(drain(end.get()).empty(),"terminal-clock tick cannot loop");
}
void bounds() {
    auto s=create();
    for (uint32_t i=0;i<LT_D_TARGETS;++i) {
        auto e=endpoint(static_cast<uint16_t>(10000+i)); ok(LT_DTarget(s.get(),&e)); ok(LT_DTarget(s.get(),&e));
    }
    auto excess=endpoint(20000); check(LT_DTarget(s.get(),&excess)==LT_D_LIMIT,"manual target cap");
    for (uint32_t i=0;i<LT_D_CONTACTS;++i) { auto e=event(10+i,1,static_cast<uint16_t>(10000+i)); ok(LT_DReceive(s.get(),&e,0)); }
    check(stats(s.get()).contacts==512 && stats(s.get()).queued_actions==512,"contact and response caps");
    auto e=event(9000); check(LT_DReceive(s.get(),&e,0)==LT_D_LIMIT && stats(s.get()).contacts==512,"new contact overflow rejected");
    e=event(10,4,10000,2); ok(LT_DReceive(s.get(),&e,0));
    ok(LT_DRefresh(s.get(),0)); check(stats(s.get()).queued_actions==512 && stats(s.get()).dropped_actions>0,"full queue bounded and drops visible");
    drain(s.get()); ok(LT_DRefresh(s.get(),0)); auto a=drain(s.get()); check(a.size()==257,"manual/known union <=256 plus abstract broadcast");
    for (size_t i=0;i<a.size();++i) for(size_t j=i+1;j<a.size();++j)
        check(a[i].broadcast!=a[j].broadcast || a[i].endpoint.port!=a[j].endpoint.port,"targets deduplicated");
    uint32_t n=99; check(LT_DDrain(s.get(),nullptr,1,&n)==LT_D_INVALID && n==0,"drain failure clears count");
    ok(LT_DRefresh(s.get(),0)); ok(LT_DDrain(s.get(),nullptr,0,&n)); check(n==257,"nondraining query");
    LT_DAction one={}; ok(LT_DDrain(s.get(),&one,0,&n)); check(n==0 && stats(s.get()).queued_actions==257,"zero-capacity non-query drain is a no-op");
    ok(LT_DDrain(s.get(),&one,1,&n)); check(n==1 && stats(s.get()).queued_actions==256,"partial drain");
    LT_DContact missing={}; missing.online=1; check(LT_DGet(s.get(),512,&missing)==LT_D_MISSING && !missing.online,"missing snapshot clears output");
    LT_DStats status={}; status.contacts=9; check(LT_DStatus(nullptr,&status)==LT_D_INVALID && !status.contacts,"stats failure clears");
    LT_Discovery *invalid=s.get(); check(LT_DCreate(nullptr,68,0,&invalid)==LT_D_INVALID && !invalid,"create failure clears");
    LT_DFree(nullptr);
}
void wire() {
    const auto source=endpoint(40000);
    for (uint32_t f:{uint32_t(LT_D_V1),uint32_t(LT_D_IPDICT)}) for(uint32_t mode=1;mode<=4;++mode) {
        auto e=event(2,mode); e.options=UINT32_MAX;
        const auto w=encode(e,f); LT_DEvent decoded={}; ok(LT_DDecode(w.data(),static_cast<uint32_t>(w.size()),&source,&decoded));
        check(decoded.mode==mode && decoded.source.port==40000 && decoded.name_length==e.name_length && std::memcmp(decoded.name,e.name,e.name_length)==0,"semantic discovery round trip and actual source");
        check(decoded.options==0x01800000,"no crypto/file/printing capability echo");
        if (f==LT_D_IPDICT) {
            for(uint32_t n=0;n<w.size();++n) { decoded.mode=99; check(LT_DDecode(w.data(),n,&source,&decoded)!=0 && decoded.mode==0,"IPDict truncation rejected and clears"); }
        } else {
            for(uint32_t n=0;n<w.size();++n) check(LT_DDecode(w.data(),n,&source,&decoded)!=0,"v1 truncation rejected");
        }
        auto garbage=w; garbage.push_back('X');
        if(f==LT_D_IPDICT) check(LT_DDecode(garbage.data(),static_cast<uint32_t>(garbage.size()),&source,&decoded)==LT_D_INVALID,"UDP IPDict tail rejected");
        uint32_t n=99; uint8_t sentinel=0xcc; check(LT_DEncode(&e,f,&sentinel,1,&n)==LT_D_BUFFER && sentinel==0xcc && n==w.size(),"encoder no partial write");
    }
    // Synthetic legacy broadcast with UTF-8 metadata, derived from MakeMsg/ResolveMsg.
    std::string text="1:5:"+token(2)+":LEGACY:16777217:old";
    text+='\0'; text+="group"; text+='\0'; text+="\nUN:"+token(3)+u8"\nHN:中文主机\nNN:中文昵称\nGN:测试组\nVS:1";
    LT_DEvent e={}; ok(LT_DDecode(reinterpret_cast<const uint8_t *>(text.data()),static_cast<uint32_t>(text.size()),&source,&e));
    check(std::memcmp(e.token,token(3).data(),68)==0 && e.name_length==12 && e.host_length==12,"UTF-8 discovery overrides");
    auto bad=text+"\nUN:"+token(2); check(LT_DDecode(reinterpret_cast<const uint8_t *>(bad.data()),static_cast<uint32_t>(bad.size()),&source,&e)==LT_D_INVALID,"ambiguous metadata rejected");
    bad="1:5:"+token(2)+":HOST:1:"+u8"中文"; bad+='\0';
    check(LT_DDecode(reinterpret_cast<const uint8_t *>(bad.data()),static_cast<uint32_t>(bad.size()),&source,&e)==LT_D_UNSUPPORTED,"legacy codepage explicit unsupported");
    bad="1:5:"+token(2)+":HOST:32:business"; bad+='\0';
    check(LT_DDecode(reinterpret_cast<const uint8_t *>(bad.data()),static_cast<uint32_t>(bad.size()),&source,&e)==LT_D_UNSUPPORTED,"business mode unsupported");
    // ENCRYPTOPT/FILEATTACHOPT in discovery announce peer capabilities, not an encrypted body.
    const uint32_t peerOptions=0x03e00000;
    bad="1:6:"+token(2)+":HOST:"+std::to_string(peerOptions|1)+":peer"; bad+='\0';
    ok(LT_DDecode(reinterpret_cast<const uint8_t *>(bad.data()),static_cast<uint32_t>(bad.size()),&source,&e));
    check(e.options==peerOptions,"remote capabilities do not imply encrypted discovery content");
    // IPDict self-reported route cannot replace recvfrom's actual source.
    LT_IPContainer *dict=nullptr; check(LT_IPCreate(LT_IP_DICT,&dict)==0,"create synthetic discovery dict");
    std::unique_ptr<LT_IPContainer,decltype(&LT_IPFree)> owner(dict,LT_IPFree);
    auto putInt=[&](const char *k,int64_t v){check(LT_IPPutInt(dict,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),v)==0,"put int");};
    auto put=[&](const char *k,const std::string &v){check(LT_IPPutBytes(dict,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),reinterpret_cast<const uint8_t *>(v.data()),static_cast<uint32_t>(v.size()))==0,"put value");};
    putInt("VER",3); putInt("PKT",9); put("UID",token(2)); put("HID","PEER"); putInt("CMD",1); putInt("FLG",0); put("IPAD","10.99.1.1"); putInt("PORT",2425);
    auto decodeDict=[&](){uint32_t n=0; check(!LT_IPPack(dict,LT_IP_FRAME,nullptr,0,&n),"dict query"); std::vector<uint8_t> w(n); check(!LT_IPPack(dict,LT_IP_FRAME,w.data(),n,&n),"dict pack"); return LT_DDecode(w.data(),n,&source,&e);};
    putInt("STAT",peerOptions);
    ok(decodeDict()); check(e.source.port==40000 && e.source.address[0]==127 && e.options==peerOptions,"ignore self-reported routes and retain remote capability information");
    put("SIGN","fake"); check(decodeDict()==LT_D_UNSUPPORTED && e.mode==0,"signature envelope unsupported and no partial event");
    auto s=create(); auto a=event(2); auto w=encode(a,LT_D_V1); w[0]='?';
    if(LT_DDecode(w.data(),static_cast<uint32_t>(w.size()),&source,&e)==0) ok(LT_DReceive(s.get(),&e,0));
    check(!stats(s.get()).contacts,"invalid frame cannot update state");
}
}
int main() { stateRules(); scheduling(); bounds(); wire(); std::cout<<"PASS discovery fake-clock rules, identity/routes/leases/replies, bounded targets/actions, clock rollback/overflow, v1/IPDict semantic adapters\n"; }
