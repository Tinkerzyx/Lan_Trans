#include "CryptoInternal.h"
#include "IPDict.h"
#include <algorithm>
#include <cstring>
#include <memory>
#include <new>
#include <vector>
namespace lt_crypto {
void wipe(void *p,uint32_t n) noexcept {volatile uint8_t *b=static_cast<volatile uint8_t *>(p);while(n--)*b++=0;}
struct Buffer {
    std::vector<uint8_t> bytes;
    Buffer()=default;explicit Buffer(uint32_t n):bytes(n){}
    Buffer(const Buffer &)=delete;Buffer &operator=(const Buffer &)=delete;
    Buffer(Buffer &&)=default;
    ~Buffer(){if(!bytes.empty())wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));}
    uint8_t *data(){return bytes.data();}const uint8_t *data()const{return bytes.data();}
    uint32_t size()const{return static_cast<uint32_t>(bytes.size());}
};
namespace {
struct Error {int32_t status;};
void require(bool ok,int32_t status=LT_C_FORMAT){if(!ok)throw Error{status};}
using Dict=std::unique_ptr<LT_IPContainer,decltype(&LT_IPFree)>;
void ip(int32_t status){if(status)throw Error{status==LT_IP_MEMORY?LT_C_MEMORY:status==LT_IP_LIMIT?LT_C_LIMIT:LT_C_FORMAT};}
Dict make(){LT_IPContainer *p=nullptr;ip(LT_IPCreate(LT_IP_DICT,&p));return Dict(p,LT_IPFree);}
Dict parse(const uint8_t *p,uint32_t n){
    require(p && n,LT_C_ARGUMENT);require(n<=LT_C_MAX_FRAME,LT_C_LIMIT);
    LT_IPContainer *raw=nullptr;uint32_t used=0;const auto status=LT_IPParse(p,n,LT_IP_FRAME,&raw,&used);Dict d(raw,LT_IPFree);ip(status);require(used==n);return d;
}
uint32_t count(const LT_IPContainer *d){uint32_t n=0;ip(LT_IPCount(d,&n));return n;}
LT_IPBytes entry(const LT_IPContainer *d,uint32_t i,LT_IPBytes *key=nullptr){LT_IPBytes k={},v={};ip(LT_IPEntry(d,i,&k,&v));if(key)*key=k;return v;}
bool is(LT_IPBytes key,const char *text){return key.length==std::strlen(text) && std::memcmp(key.data,text,key.length)==0;}
LT_IPBytes get(const LT_IPContainer *d,const char *key){uint32_t i=0;ip(LT_IPFind(d,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),&i));return entry(d,i);}
int64_t integer(const LT_IPContainer *d,const char *key){uint32_t i=0;int64_t value=0;ip(LT_IPFind(d,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),&i));ip(LT_IPInt(d,i,&value));return value;}
void put(LT_IPContainer *d,const char *key,const uint8_t *v,uint32_t n){ip(LT_IPPutBytes(d,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),v,n));}
void putInt(LT_IPContainer *d,const char *key,int64_t value){ip(LT_IPPutInt(d,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),value));}
Buffer pack(const LT_IPContainer *d){uint32_t n=0;ip(LT_IPPack(d,LT_IP_FRAME,nullptr,0,&n));require(n<=LT_C_MAX_FRAME,LT_C_LIMIT);Buffer out(n);ip(LT_IPPack(d,LT_IP_FRAME,out.data(),n,&n));return out;}
Dict copy(const LT_IPContainer *source,bool stripSignature){
    auto d=make();const uint32_t n=count(source);
    for(uint32_t i=0;i<n;++i){LT_IPBytes k={};const auto v=entry(source,i,&k);if(is(k,"SIGN")){require(i==n-1);if(stripSignature)continue;}ip(LT_IPPutBytes(d.get(),k.data,k.length,v.data,v.length));}
    return d;
}
Buffer signFrame(const LT_CKey *key,const uint8_t *p,uint32_t n,uint32_t advertised=0x40500004){
    auto source=parse(p,n);auto d=copy(source.get(),true);uint8_t modulus[256]={};require(backend::keyInfo(key,modulus),LT_C_CRYPTO);
    putInt(d.get(),"PUBE",65537);put(d.get(),"PUBN",modulus,256);putInt(d.get(),"EF",0x40000000);putInt(d.get(),"EC",advertised);
    auto covered=pack(d.get());uint8_t signature[256]={};require(backend::sign(key,covered.data(),covered.size(),signature),LT_C_CRYPTO);put(d.get(),"SIGN",signature,256);return pack(d.get());
}
Buffer verifyFrame(const LT_CKey *trusted,const uint8_t *p,uint32_t n){
    auto d=parse(p,n);const uint32_t size=count(d.get());require(size>0);LT_IPBytes last={};const auto signature=entry(d.get(),size-1,&last);require(is(last,"SIGN") && signature.length==256);
    require(integer(d.get(),"EF")==0x40000000,LT_C_UNSUPPORTED);
    // EC advertises peer capabilities; EF selects this packet's actual suite.
    // Authenticate EC without requiring the peer to advertise our exact features.
    const int64_t capabilities=integer(d.get(),"EC");
    require(capabilities>=0 && capabilities<=UINT32_MAX,LT_C_UNSUPPORTED);
    require(integer(d.get(),"PUBE")==65537,LT_C_UNSUPPORTED);const auto pub=get(d.get(),"PUBN");require(pub.length==256);
    uint8_t modulus[256]={};require(backend::keyInfo(trusted,modulus) && std::memcmp(pub.data,modulus,256)==0,LT_C_CRYPTO);
    auto coveredDict=copy(d.get(),true);auto covered=pack(coveredDict.get());require(backend::verify(trusted,covered.data(),covered.size(),signature.data),LT_C_CRYPTO);return covered;
}
void initial(uint8_t *out,uint32_t cap,uint32_t *n){if(n)*n=0;if(out)wipe(out,std::min<uint32_t>(cap,LT_C_MAX_FRAME));}
int32_t deliver(const Buffer &result,uint8_t *out,uint32_t cap,uint32_t *n){
    if(!out && !cap){*n=result.size();return LT_C_OK;}
    if(cap<result.size()){*n=result.size();return LT_C_BUFFER;}
    std::memcpy(out,result.data(),result.size());*n=result.size();return LT_C_OK;
}
template<class F>int32_t boundary(uint8_t *out,uint32_t cap,uint32_t *n,F work){
    initial(out,cap,n);if(!n || (!out && cap))return LT_C_ARGUMENT;
    try{return work();}catch(const Error &e){return e.status;}catch(const std::bad_alloc &){return LT_C_MEMORY;}catch(...){return LT_C_CRYPTO;}
}
}
int32_t sealCapabilities(const LT_CKey *sender,const LT_CKey *recipient,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written,Random rng,uint32_t advertised){
    return boundary(out,cap,written,[&](){
        require(sender && recipient && rng,LT_C_ARGUMENT);auto signedFrame=signFrame(sender,p,n,advertised);uint8_t publicModulus[256]={};require(backend::keyInfo(recipient,publicModulus),LT_C_CRYPTO);
        auto envelope=make();Buffer zeroIv(16),zeroEk(256),zeroEb(signedFrame.size());
        putInt(envelope.get(),"EF",0x500004);put(envelope.get(),"EI",zeroIv.data(),16);put(envelope.get(),"EK",zeroEk.data(),256);put(envelope.get(),"EB",zeroEb.data(),zeroEb.size());
        auto dummy=pack(envelope.get());
        if((!out && !cap) || cap<dummy.size())return deliver(dummy,out,cap,written);
        Buffer secrets(48);require(rng(secrets.data(),48),LT_C_CRYPTO);uint8_t wrapped[256]={};
        require(backend::wrap(recipient,secrets.data(),wrapped),LT_C_CRYPTO);Buffer encrypted(signedFrame.size());
        require(backend::ctr(secrets.data(),secrets.data()+32,signedFrame.data(),signedFrame.size(),encrypted.data()),LT_C_CRYPTO);
        put(envelope.get(),"EI",secrets.data()+32,16);put(envelope.get(),"EK",wrapped,256);put(envelope.get(),"EB",encrypted.data(),encrypted.size());auto result=pack(envelope.get());return deliver(result,out,cap,written);
    });
}
int32_t sealWithRandom(const LT_CKey *sender,const LT_CKey *recipient,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written,Random rng){return sealCapabilities(sender,recipient,p,n,out,cap,written,rng,0x40500004);}
}
extern "C" int32_t LT_CSign(const LT_CKey *key,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written){
    return lt_crypto::boundary(out,cap,written,[&](){lt_crypto::require(key,LT_C_ARGUMENT);auto result=lt_crypto::signFrame(key,p,n);return lt_crypto::deliver(result,out,cap,written);});
}
extern "C" int32_t LT_CVerify(const LT_CKey *key,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written){
    return lt_crypto::boundary(out,cap,written,[&](){lt_crypto::require(key,LT_C_ARGUMENT);auto result=lt_crypto::verifyFrame(key,p,n);return lt_crypto::deliver(result,out,cap,written);});
}
extern "C" int32_t LT_CSeal(const LT_CKey *sender,const LT_CKey *recipient,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written){
    return lt_crypto::sealWithRandom(sender,recipient,p,n,out,cap,written,lt_crypto::backend::random);
}
extern "C" int32_t LT_COpen(const LT_CKey *recipient,const LT_CKey *trusted,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written){
    return lt_crypto::boundary(out,cap,written,[&](){
        lt_crypto::require(recipient && trusted,LT_C_ARGUMENT);auto d=lt_crypto::parse(p,n);lt_crypto::require(lt_crypto::count(d.get())==4,LT_C_UNSUPPORTED);
        const char *keys[]={"EF","EI","EK","EB"};for(uint32_t i=0;i<4;++i){LT_IPBytes k={};lt_crypto::entry(d.get(),i,&k);lt_crypto::require(lt_crypto::is(k,keys[i]),LT_C_UNSUPPORTED);}
        lt_crypto::require(lt_crypto::integer(d.get(),"EF")==0x500004,LT_C_UNSUPPORTED);
        const auto iv=lt_crypto::get(d.get(),"EI"),wrapped=lt_crypto::get(d.get(),"EK"),ciphertext=lt_crypto::get(d.get(),"EB");
        lt_crypto::require(iv.length==16 && wrapped.length==256 && ciphertext.length>0);
        lt_crypto::Buffer session(32),plain(ciphertext.length);
        lt_crypto::require(lt_crypto::backend::unwrap(recipient,wrapped.data,session.data()),LT_C_CRYPTO);
        lt_crypto::require(lt_crypto::backend::ctr(session.data(),iv.data,ciphertext.data,ciphertext.length,plain.data()),LT_C_CRYPTO);
        try{auto checked=lt_crypto::verifyFrame(trusted,plain.data(),plain.size());}catch(...){throw lt_crypto::Error{LT_C_CRYPTO};}
        return lt_crypto::deliver(plain,out,cap,written);
    });
}

extern "C" int32_t LT_CSealFile(const LT_CKey *sender,const LT_CKey *recipient,const uint8_t *p,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written){return lt_crypto::sealCapabilities(sender,recipient,p,n,out,cap,written,lt_crypto::backend::random,0x41d00004);}
