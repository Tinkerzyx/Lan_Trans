#include "../../shared/engine/Crypto.h"
#include "../../shared/engine/CryptoInternal.h"
#include "../../shared/engine/IPDict.h"
#include "../../platform/macos/MacCrypto.h"
#include <algorithm>
#include <cstring>
#include <fstream>
#include <iostream>
#include <map>
#include <memory>
#include <sstream>
#include <string>
#include <vector>
using Bytes=std::vector<uint8_t>;using Fields=std::map<std::string,Bytes>;
namespace {
void check(bool ok,const char *message){if(!ok){std::cerr<<"FAIL crypto: "<<message<<'\n';std::exit(1);}}
void ok(int32_t s){check(s==LT_C_OK,"operation failed (no sensitive values logged)");}
Bytes unhex(const std::string &hex){check(hex.size()%2==0,"hex length");Bytes v;for(size_t i=0;i<hex.size();i+=2)v.push_back(static_cast<uint8_t>(std::stoul(hex.substr(i,2),nullptr,16)));return v;}
Fields load(const char *path){std::ifstream f(path);check(f.good(),"open fixture");Fields out;std::string line;while(std::getline(f,line)){if(line.empty()||line[0]=='#')continue;const auto sep=line.find(' ');check(sep!=std::string::npos,"fixture line");check(out.emplace(line.substr(0,sep),unhex(line.substr(sep+1))).second,"duplicate fixture");}return out;}
void emit(std::ostream &f,const std::string &name,const Bytes &v){f<<name<<' ';for(uint8_t c:v)f<<"0123456789abcdef"[c>>4]<<"0123456789abcdef"[c&15];f<<'\n';}
using Key=std::unique_ptr<LT_CKey,decltype(&LT_MacCryptoKeyFree)>;
Key key(const Bytes &der,bool priv){LT_CKey *out=nullptr;ok(LT_MacCryptoKeyImport(der.data(),static_cast<uint32_t>(der.size()),priv?1:0,&out));return Key(out,LT_MacCryptoKeyFree);}
using Dict=std::unique_ptr<LT_IPContainer,decltype(&LT_IPFree)>;
Dict parse(const Bytes &v){LT_IPContainer *d=nullptr;uint32_t used=0;check(!LT_IPParse(v.data(),static_cast<uint32_t>(v.size()),LT_IP_FRAME,&d,&used)&&used==v.size(),"fixture dictionary");return Dict(d,LT_IPFree);}
Bytes field(const Bytes &v,const char *name){auto d=parse(v);uint32_t i=0;LT_IPBytes k={},b={};check(!LT_IPFind(d.get(),reinterpret_cast<const uint8_t *>(name),static_cast<uint32_t>(std::strlen(name)),&i),"find field");check(!LT_IPEntry(d.get(),i,&k,&b),"read field");return Bytes(b.data,b.data+b.length);}
template<class F>Bytes output(F operation){uint32_t n=999;ok(operation(nullptr,0,&n));check(n>0&&n<=60000,"output size");Bytes out(n+1,0xcc);uint32_t used=0;ok(operation(out.data(),n,&used));check(used==n && out[n]==0xcc,"exact output and no terminator");out.resize(n);return out;}
Bytes sign(const LT_CKey *k,const Bytes &v){return output([&](uint8_t *p,uint32_t cap,uint32_t *n){return LT_CSign(k,v.data(),static_cast<uint32_t>(v.size()),p,cap,n);});}
Bytes verify(const LT_CKey *k,const Bytes &v){return output([&](uint8_t *p,uint32_t cap,uint32_t *n){return LT_CVerify(k,v.data(),static_cast<uint32_t>(v.size()),p,cap,n);});}
Bytes seal(const LT_CKey *s,const LT_CKey *r,const Bytes &v){return output([&](uint8_t *p,uint32_t cap,uint32_t *n){return LT_CSeal(s,r,v.data(),static_cast<uint32_t>(v.size()),p,cap,n);});}
Bytes open(const LT_CKey *r,const LT_CKey *s,const Bytes &v){return output([&](uint8_t *p,uint32_t cap,uint32_t *n){return LT_COpen(r,s,v.data(),static_cast<uint32_t>(v.size()),p,cap,n);});}
void zero(const Bytes &v){check(std::all_of(v.begin(),v.end(),[](uint8_t c){return c==0;}),"failure buffer zeroed");}
bool failRng(uint8_t *p,uint32_t n){if(n)p[0]=0x55;return false;}
Bytes pack(const LT_IPContainer *d){uint32_t n=0;check(!LT_IPPack(d,LT_IP_FRAME,nullptr,0,&n),"pack query");Bytes v(n);check(!LT_IPPack(d,LT_IP_FRAME,v.data(),n,&n),"pack");return v;}
void put(LT_IPContainer *d,const char *k,const Bytes &v){check(!LT_IPPutBytes(d,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),v.data(),static_cast<uint32_t>(v.size())),"put test field");}
}
int main(int argc,char **argv){
    check(argc==6,"keys reference negative-flat output capability-reference paths required");const auto keys=load(argv[1]),vectors=load(argv[2]);
    auto sender=key(keys.at("sender.private_der"),true),recipient=key(keys.at("recipient.private_der"),true);
    auto senderPub=key(keys.at("sender.public_der"),false),recipientPub=key(keys.at("recipient.public_der"),false);
    std::ofstream generated(argv[4],std::ios::binary);check(generated.good(),"open Mac synthetic output");generated<<"# Independently generated Mac Security/CommonCrypto TEST vectors; public synthetic keys only, NOT a capture\n";
    for(bool reverse:{false,true})for(const char *label:{"empty","utf8-binary"}){
        const auto *s=reverse?recipient.get():sender.get();const auto *r=reverse?sender.get():recipient.get();const auto *trusted=reverse?recipientPub.get():senderPub.get();const auto *rp=reverse?senderPub.get():recipientPub.get();
        const std::string prefix=std::string(reverse?"recipient-":"sender-")+label+".";const auto &plain=vectors.at(prefix+"unsigned");
        check(sign(s,plain)==vectors.at(prefix+"signed"),"exact Windows signed bytes");
        check(sign(s,vectors.at(prefix+"signed"))==vectors.at(prefix+"signed"),"re-sign removes/replaces old SIGN");
        check(verify(trusted,vectors.at(prefix+"signed"))==vectors.at(prefix+"covered"),"exact rebuilt covered frame");
        check(open(r,trusted,vectors.at(prefix+"envelope"))==vectors.at(prefix+"signed"),"actual Mac Open accepts Windows envelope");
        const auto signedFrame=sign(s,plain),covered=verify(trusted,signedFrame),envelope=seal(s,rp,plain);
        check(envelope!=vectors.at(prefix+"envelope"),"new random envelope not copied");check(open(r,trusted,envelope)==signedFrame,"own fresh Mac Open");
        const auto ek=field(envelope,"EK"),iv=field(envelope,"EI");Bytes session(32);check(lt_crypto::backend::unwrap(r,ek.data(),session.data()),"test-only unwrap fresh session");
        emit(generated,prefix+"unsigned",plain);emit(generated,prefix+"covered",covered);emit(generated,prefix+"signed",signedFrame);emit(generated,prefix+"envelope",envelope);emit(generated,prefix+"session_key",session);emit(generated,prefix+"iv",iv);lt_crypto::wipe(session.data(),32);
    }
    const auto capabilities=load(argv[5]);
    for(bool reverse:{false,true})for(const char *label:{"empty","utf8-binary"}){
        const std::string prefix=std::string(reverse?"recipient-":"sender-")+label+".";
        const auto *trusted=reverse?recipientPub.get():senderPub.get();const auto *r=reverse?sender.get():recipient.get();
        check(verify(trusted,capabilities.at(prefix+"signed"))==capabilities.at(prefix+"covered"),"extra Windows EC capabilities verified");
        check(open(r,trusted,capabilities.at(prefix+"envelope"))==capabilities.at(prefix+"signed"),"extra Windows EC capabilities opened");
    }
    std::cout<<"PASS 4 additional real Windows EC capability signatures/envelopes\n";
    emit(generated,"ctr.key",vectors.at("ctr.key"));emit(generated,"ctr.iv",vectors.at("ctr.iv"));
    for(uint32_t n:{1u,15u,16u,17u,31u,32u,257u}){
        Bytes plain(n),cipher(n),split(n);for(uint32_t i=0;i<n;++i)plain[i]=static_cast<uint8_t>(i);
        check(lt_crypto::backend::ctr(vectors.at("ctr.key").data(),vectors.at("ctr.iv").data(),plain.data(),n,cipher.data()),"CTR primitive");check(cipher==vectors.at("ctr."+std::to_string(n)),"Windows CTR counter carry/partial length");
        LT_MacCtr *stream=nullptr;ok(LT_MacCtrCreate(vectors.at("ctr.key").data(),32,vectors.at("ctr.iv").data(),16,&stream));
        for(uint32_t i=0;i<n;++i){uint32_t used=0;ok(LT_MacCtrUpdate(stream,plain.data()+i,1,split.data()+i,1,&used));check(used==1,"stream length");}LT_MacCtrFree(stream);check(split==cipher,"fragmented CTR retains offset");emit(generated,"ctr."+std::to_string(n),cipher);
    }
    std::ifstream negative(argv[3]);check(negative.good(),"negative input");std::string line;uint32_t rejected=0;
    while(std::getline(negative,line)){
        if(line.empty())continue;std::istringstream f(line);std::string name,kind,hex;f>>name>>kind>>hex;const auto bytes=unhex(hex);Bytes out(60000,0xcc);uint32_t n=999;int32_t status=0;
        if(kind=="signed")status=LT_CVerify(senderPub.get(),bytes.data(),static_cast<uint32_t>(bytes.size()),out.data(),60000,&n);
        else status=LT_COpen(kind=="wrong-recipient"?sender.get():recipient.get(),kind=="wrong-sender"?recipientPub.get():senderPub.get(),bytes.data(),static_cast<uint32_t>(bytes.size()),out.data(),60000,&n);
        check(status!=0 && n==0,"all negative fixtures fail without plaintext");zero(out);++rejected;
    }check(rejected==17,"all seventeen fixed negatives");
    const auto &plain=vectors.at("sender-empty.unsigned");Bytes out(60000,0xcc);uint32_t n=999;
    for(const auto &cap:std::vector<Bytes>{{'-','1'},{'1','0','0','0','0','0','0','0','0'}}){
        auto d=parse(vectors.at("sender-empty.signed"));put(d.get(),"EC",cap);auto badCap=pack(d.get());out.assign(60000,0xcc);
        check(LT_CVerify(senderPub.get(),badCap.data(),static_cast<uint32_t>(badCap.size()),out.data(),60000,&n)==LT_C_UNSUPPORTED && !n,"EC rejects negative/over-uint32");zero(out);
    }
    auto changed=parse(capabilities.at("sender-empty.signed"));put(changed.get(),"EC",Bytes{'4','0','5','0','0','0','0','4'});auto changedFrame=pack(changed.get());out.assign(60000,0xcc);
    check(LT_CVerify(senderPub.get(),changedFrame.data(),static_cast<uint32_t>(changedFrame.size()),out.data(),60000,&n)==LT_C_CRYPTO && !n,"changed EC still requires authentic signature");zero(out);
    check(lt_crypto::sealWithRandom(sender.get(),recipientPub.get(),plain.data(),static_cast<uint32_t>(plain.size()),out.data(),60000,&n,failRng)==LT_C_CRYPTO && n==0,"RNG failure no fallback");zero(out);
    out.assign(60000,0xcc);check(LT_CSign(senderPub.get(),plain.data(),static_cast<uint32_t>(plain.size()),out.data(),60000,&n)==LT_C_CRYPTO && !n,"public key cannot sign");zero(out);
    out.assign(60000,0xcc);check(LT_COpen(recipientPub.get(),senderPub.get(),vectors.at("sender-empty.envelope").data(),static_cast<uint32_t>(vectors.at("sender-empty.envelope").size()),out.data(),60000,&n)==LT_C_CRYPTO && !n,"public key cannot unwrap");zero(out);
    out.assign(60000,0xcc);check(LT_CSign(nullptr,plain.data(),static_cast<uint32_t>(plain.size()),out.data(),60000,&n)==LT_C_ARGUMENT && !n,"NULL key");zero(out);
    out.assign(60000,0xcc);check(LT_CSign(sender.get(),nullptr,0,out.data(),60000,&n)==LT_C_ARGUMENT && !n,"NULL input");zero(out);
    out.assign(60000,0xcc);check(LT_CVerify(senderPub.get(),plain.data(),60001,out.data(),60000,&n)==LT_C_LIMIT && !n,"oversize rejected before reading");zero(out);
    uint8_t small[1]={0xcc};check(LT_CSign(sender.get(),plain.data(),static_cast<uint32_t>(plain.size()),small,1,&n)==LT_C_BUFFER && n>1 && small[0]==0,"short buffer reports needed size and clears");
    LT_CKey *bad=sender.get();check(LT_MacCryptoKeyImport(nullptr,0,1,&bad)!=0 && !bad,"key import failure clears handle");
    auto junk=keys.at("sender.private_der");junk.push_back(0);check(LT_MacCryptoKeyImport(junk.data(),static_cast<uint32_t>(junk.size()),1,&bad)!=0 && !bad,"DER trailing bytes");
    check(LT_MacCryptoKeyImport(keys.at("sender.public_der").data(),static_cast<uint32_t>(keys.at("sender.public_der").size()),1,&bad)!=0 && !bad,"wrong DER key class");
    // Additional ambiguous/unsupported outer fields and duplicate SIGN wire framing.
    auto env=parse(vectors.at("sender-empty.envelope"));put(env.get(),"EXTRA",Bytes{1});auto unknown=pack(env.get());out.assign(60000,0xcc);
    check(LT_COpen(recipient.get(),senderPub.get(),unknown.data(),static_cast<uint32_t>(unknown.size()),out.data(),60000,&n)!=0 && !n,"unknown envelope field");zero(out);
    auto big=parse(plain);put(big.get(),"PAD",Bytes(60000,'x'));auto oversized=pack(big.get());out.assign(60000,0xcc);check(LT_CSeal(sender.get(),recipientPub.get(),oversized.data(),static_cast<uint32_t>(oversized.size()),out.data(),60000,&n)==LT_C_LIMIT && !n,"resource budget");zero(out);
    auto nearLimit=parse(plain);put(nearLimit.get(),"PAD",Bytes(59100,'x'));auto nearFrame=pack(nearLimit.get());
    check(sign(sender.get(),nearFrame).size()<60000,"signed frame fits alone");out.assign(60000,0xcc);
    check(LT_CSeal(sender.get(),recipientPub.get(),nearFrame.data(),static_cast<uint32_t>(nearFrame.size()),out.data(),60000,&n)==LT_C_LIMIT && !n,"outer overhead also bounded");zero(out);
    LT_MacCtr *ctr=nullptr;ok(LT_MacCtrCreate(vectors.at("ctr.key").data(),32,vectors.at("ctr.iv").data(),16,&ctr));uint8_t byte=0,encrypted=0xcc;check(LT_MacCtrUpdate(ctr,&byte,1,&encrypted,0,&n)==LT_C_BUFFER && n==1 && encrypted==0xcc,"CTR short buffer no write/advance");ok(LT_MacCtrUpdate(ctr,&byte,1,&encrypted,1,&n));check(encrypted==vectors.at("ctr.1")[0],"CTR stream unchanged after short output");LT_MacCtrFree(ctr);
    // All entry-point budgets must fail before reading beyond their input.
    ctr=nullptr;check(LT_MacCtrCreate(vectors.at("ctr.key").data(),31,vectors.at("ctr.iv").data(),16,&ctr)==LT_C_ARGUMENT && !ctr,"wrong CTR key size");
    check(LT_MacCtrCreate(vectors.at("ctr.key").data(),32,nullptr,16,&ctr)==LT_C_ARGUMENT && !ctr,"NULL CTR IV");
    ok(LT_MacCtrCreate(vectors.at("ctr.key").data(),32,vectors.at("ctr.iv").data(),16,&ctr));
    Bytes inplace(60000,0);ok(LT_MacCtrUpdate(ctr,inplace.data(),60000,inplace.data(),60000,&n));check(n==60000,"exact resource budget and in-place CTR");
    encrypted=0xcc;check(LT_MacCtrUpdate(ctr,&byte,1,&encrypted,1,&n)==LT_C_LIMIT && !n && !encrypted,"cumulative CTR budget");LT_MacCtrFree(ctr);
    auto exponent=keys.at("sender.public_der");exponent.back()=3;check(LT_MacCryptoKeyImport(exponent.data(),static_cast<uint32_t>(exponent.size()),0,&bad)!=0 && !bad,"unsupported RSA exponent");
    auto truncated=keys.at("sender.private_der");truncated.pop_back();check(LT_MacCryptoKeyImport(truncated.data(),static_cast<uint32_t>(truncated.size()),1,&bad)!=0 && !bad,"truncated private DER");
    out.assign(60000,0xcc);check(LT_CSign(sender.get(),plain.data(),static_cast<uint32_t>(plain.size()),out.data(),60000,nullptr)==LT_C_ARGUMENT,"NULL length clears output");zero(out);
    auto inner=parse(vectors.at("sender-empty.signed"));put(inner.get(),"AFTER",Bytes{1});auto misplaced=pack(inner.get());out.assign(60000,0xcc);
    check(LT_CSign(sender.get(),misplaced.data(),static_cast<uint32_t>(misplaced.size()),out.data(),60000,&n)==LT_C_FORMAT && !n,"non-final SIGN cannot be silently rewritten");zero(out);
    LT_MacCryptoKeyFree(nullptr);LT_MacCtrFree(nullptr);generated.flush();check(generated.good(),"write complete synthetic file");
    std::cout<<"PASS 4 Windows sign/open references, 7 CTR streaming vectors, 17 fail-closed negatives, DER/ABI/RNG/resource boundaries; independent Mac synthetic vectors generated\n";
}
