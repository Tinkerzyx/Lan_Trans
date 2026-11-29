#include "MacCrypto.h"
#include "../../shared/engine/CryptoBackend.h"
#include <Security/Security.h>
#include <CommonCrypto/CommonCryptor.h>
#include <algorithm>
#include <cstring>
#include <new>
struct LT_CKey {SecKeyRef key=nullptr,pub=nullptr;bool privateKey=false;uint8_t modulus[256]={};};
struct LT_MacCtr {CCCryptorRef ref=nullptr;uint64_t processed=0,limit=LT_C_MAX_FRAME;uint32_t offset=0;bool failed=false;uint8_t key[32]={},counter[16]={};};
namespace {
struct Data {const uint8_t *p=nullptr;uint32_t n=0;};
struct Der {
    const uint8_t *p;uint32_t n,pos=0;
    bool take(uint8_t tag,Data &out) {
        if(pos>=n || p[pos++]!=tag || pos>=n)return false;
        uint32_t length=p[pos++];
        if(length&128) {
            const uint32_t count=length&127;if(!count || count>4 || count>n-pos || !p[pos])return false;
            length=0;for(uint32_t i=0;i<count;++i)length=(length<<8)|p[pos++];
            if(length<128)return false;
        }
        if(length>n-pos)return false;out={p+pos,length};pos+=length;return true;
    }
    bool integer(Data &out) {
        if(!take(2,out) || !out.n || (out.p[0]&128))return false;
        if(out.n>1 && out.p[0]==0) {if(!(out.p[1]&128))return false;++out.p;--out.n;}
        return true;
    }
};
bool publicParts(const uint8_t *p,uint32_t n,bool priv,uint8_t modulus[256]) {
    if(!p || n<8 || n>4096)return false;
    Der outer={p,n};Data seq={};if(!outer.take(0x30,seq) || outer.pos!=n)return false;
    Der content={seq.p,seq.n};Data v={},m={},e={};
    if(priv && (!content.integer(v) || v.n!=1 || v.p[0]!=0))return false;
    if(!content.integer(m) || m.n!=256 || !(m.p[0]&128) || !content.integer(e) || e.n!=3 || e.p[0]!=1 || e.p[1]!=0 || e.p[2]!=1)return false;
    if(priv)for(unsigned i=0;i<6;++i){Data part={};if(!content.integer(part) || part.n>(i==0?256u:128u) || (part.n==1 && part.p[0]==0))return false;}
    if(content.pos!=content.n)return false;std::memcpy(modulus,m.p,256);return true;
}
struct CF {
    CFTypeRef value=nullptr;
    explicit CF(CFTypeRef v=nullptr):value(v){}
    ~CF(){if(value)CFRelease(value);}
    CF(const CF &)=delete;CF &operator=(const CF &)=delete;
};
CFDataRef data(const uint8_t *p,uint32_t n) {return CFDataCreateWithBytesNoCopy(kCFAllocatorDefault,p,n,kCFAllocatorNull);}
void clear(uint8_t *p,uint32_t cap,uint32_t *n) {if(n)*n=0;if(p)lt_crypto::wipe(p,std::min<uint32_t>(cap,LT_C_MAX_FRAME));}
}
extern "C" int32_t LT_MacCryptoKeyImport(const uint8_t *der,uint32_t n,uint32_t priv,LT_CKey **out) {
    if(out)*out=nullptr;if(!out || !der || !n || priv>1)return LT_C_ARGUMENT;
    uint8_t modulus[256]={};if(!publicParts(der,n,priv!=0,modulus))return LT_C_FORMAT;
    const void *keys[]={kSecAttrKeyType,kSecAttrKeyClass};const void *values[]={kSecAttrKeyTypeRSA,priv?kSecAttrKeyClassPrivate:kSecAttrKeyClassPublic};
    CF attrs(CFDictionaryCreate(kCFAllocatorDefault,keys,values,2,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks));CF bytes(data(der,n));
    if(!attrs.value || !bytes.value)return LT_C_MEMORY;
    CFErrorRef error=nullptr;
    SecKeyRef key=SecKeyCreateWithData(static_cast<CFDataRef>(bytes.value),static_cast<CFDictionaryRef>(attrs.value),&error);if(error)CFRelease(error);
    if(!key)return LT_C_CRYPTO;
    if(!priv)CFRetain(key);
    SecKeyRef pub=priv?SecKeyCopyPublicKey(key):key;
    if(!pub || SecKeyGetBlockSize(key)!=256){if(pub)CFRelease(pub);CFRelease(key);return LT_C_CRYPTO;}
    error=nullptr;CF publicDer(SecKeyCopyExternalRepresentation(pub,&error));if(error)CFRelease(error);
    uint8_t actual[256]={};
    if(!publicDer.value || !publicParts(CFDataGetBytePtr(static_cast<CFDataRef>(publicDer.value)),static_cast<uint32_t>(CFDataGetLength(static_cast<CFDataRef>(publicDer.value))),false,actual) || std::memcmp(actual,modulus,256)) {CFRelease(pub);CFRelease(key);return LT_C_CRYPTO;}
    auto result=new(std::nothrow)LT_CKey;if(!result){CFRelease(pub);CFRelease(key);return LT_C_MEMORY;}
    result->key=key;result->pub=pub;result->privateKey=priv!=0;std::memcpy(result->modulus,modulus,256);*out=result;return LT_C_OK;
}
extern "C" void LT_MacCryptoKeyFree(LT_CKey *key){if(key){CFRelease(key->pub);CFRelease(key->key);delete key;}}
extern "C" int32_t LT_MacCtrCreate(const uint8_t *key,uint32_t kn,const uint8_t *iv,uint32_t in,LT_MacCtr **out){
    if(out)*out=nullptr;if(!out || !key || !iv || kn!=32 || in!=16)return LT_C_ARGUMENT;
    auto c=new(std::nothrow)LT_MacCtr;if(!c)return LT_C_MEMORY;
    if(CCCryptorCreateWithMode(kCCEncrypt,kCCModeCTR,kCCAlgorithmAES,ccNoPadding,iv,key,32,nullptr,0,0,kCCModeOptionCTR_BE,&c->ref)!=kCCSuccess){delete c;return LT_C_CRYPTO;}
    std::memcpy(c->key,key,32);std::memcpy(c->counter,iv,16);*out=c;return LT_C_OK;
}
extern "C" int32_t LT_MacFileCtrCreate(const uint8_t *key,const uint8_t *iv,LT_MacCtr **out){auto status=LT_MacCtrCreate(key,32,iv,16,out);if(!status)(*out)->limit=64ULL*1024*1024*1024+8192;return status;}
extern "C" int32_t LT_MacCtrUpdate(LT_MacCtr *c,const uint8_t *input,uint32_t n,uint8_t *out,uint32_t cap,uint32_t *written){
    if(written)*written=0;
    // Permit exact in-place CTR; no clearing before success may destroy its input.
    if(!c || !written || (!input && n) || (!out && cap)){clear(out,cap,written);return LT_C_ARGUMENT;}
    if(c->failed){clear(out,cap,written);return LT_C_CRYPTO;}
    if(n>c->limit-c->processed){clear(out,cap,written);return LT_C_LIMIT;}
    if(cap<n || (!out && n)){clear(out,cap,written);*written=n;return LT_C_BUFFER;}
    if(!n)return LT_C_OK;
    uint32_t done=0;
    while(done<n) {
        // CommonCrypto increments the low 64 bits only. End each call before
        // that rollover, then restart the SDK mode with our full 128-bit IV.
        uint64_t low=0;for(unsigned i=8;i<16;++i)low=(low<<8)|c->counter[i];
        uint32_t chunk=n-done;
        if(low>UINT64_MAX-3750) {
            const uint64_t untilWrap=(UINT64_MAX-low)*16+(16-c->offset);
            if(untilWrap<chunk)chunk=static_cast<uint32_t>(untilWrap);
        }
        size_t used=0;
        if(CCCryptorUpdate(c->ref,input+done,chunk,out+done,chunk,&used)!=kCCSuccess || used!=chunk){c->failed=true;clear(out,cap,written);return LT_C_CRYPTO;}
        uint32_t blocks=(c->offset+chunk)/16;c->offset=(c->offset+chunk)%16;
        bool rollover=false;
        while(blocks--) {
            for(int i=15;i>=0;--i) {if(++c->counter[i])break;if(i==8)rollover=true;}
        }
        if(rollover) {
            CCCryptorRelease(c->ref);c->ref=nullptr;
            if(CCCryptorCreateWithMode(kCCEncrypt,kCCModeCTR,kCCAlgorithmAES,ccNoPadding,c->counter,c->key,32,nullptr,0,0,kCCModeOptionCTR_BE,&c->ref)!=kCCSuccess){c->failed=true;clear(out,cap,written);return LT_C_CRYPTO;}
        }
        done+=chunk;
    }
    c->processed+=n;*written=n;return LT_C_OK;
}
extern "C" void LT_MacCtrFree(LT_MacCtr *c){if(c){if(c->ref)CCCryptorRelease(c->ref);lt_crypto::wipe(c->key,32);lt_crypto::wipe(c->counter,16);delete c;}}
namespace lt_crypto::backend {
bool keyInfo(const LT_CKey *key,uint8_t modulus[256]){if(!key)return false;std::memcpy(modulus,key->modulus,256);return true;}
bool sign(const LT_CKey *key,const uint8_t *p,uint32_t n,uint8_t out[256]) {
    if(!key || !key->privateKey)return false;CF message(data(p,n));if(!message.value)return false;CFErrorRef error=nullptr;
    CF sig(SecKeyCreateSignature(key->key,kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256,static_cast<CFDataRef>(message.value),&error));if(error)CFRelease(error);
    if(!sig.value || CFDataGetLength(static_cast<CFDataRef>(sig.value))!=256)return false;
    std::memcpy(out,CFDataGetBytePtr(static_cast<CFDataRef>(sig.value)),256);return true;
}
bool verify(const LT_CKey *key,const uint8_t *p,uint32_t n,const uint8_t sig[256]) {
    if(!key)return false;CF message(data(p,n)),signature(data(sig,256));if(!message.value || !signature.value)return false;CFErrorRef error=nullptr;
    const bool result=SecKeyVerifySignature(key->pub,kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256,static_cast<CFDataRef>(message.value),static_cast<CFDataRef>(signature.value),&error);if(error)CFRelease(error);return result;
}
bool wrap(const LT_CKey *key,const uint8_t session[32],uint8_t out[256]) {
    if(!key)return false;CF input(data(session,32));if(!input.value)return false;CFErrorRef error=nullptr;
    CF encrypted(SecKeyCreateEncryptedData(key->pub,kSecKeyAlgorithmRSAEncryptionPKCS1,static_cast<CFDataRef>(input.value),&error));if(error)CFRelease(error);
    if(!encrypted.value || CFDataGetLength(static_cast<CFDataRef>(encrypted.value))!=256)return false;
    std::memcpy(out,CFDataGetBytePtr(static_cast<CFDataRef>(encrypted.value)),256);return true;
}
bool unwrap(const LT_CKey *key,const uint8_t wrapped[256],uint8_t out[32]) {
    if(!key || !key->privateKey)return false;CF input(data(wrapped,256));if(!input.value)return false;CFErrorRef error=nullptr;
    CF decrypted(SecKeyCreateDecryptedData(key->key,kSecKeyAlgorithmRSAEncryptionPKCS1,static_cast<CFDataRef>(input.value),&error));if(error)CFRelease(error);
    if(!decrypted.value || CFDataGetLength(static_cast<CFDataRef>(decrypted.value))!=32)return false;
    std::memcpy(out,CFDataGetBytePtr(static_cast<CFDataRef>(decrypted.value)),32);return true;
}
bool ctr(const uint8_t key[32],const uint8_t iv[16],const uint8_t *p,uint32_t n,uint8_t *out) {
    LT_MacCtr *c=nullptr;if(LT_MacCtrCreate(key,32,iv,16,&c))return false;uint32_t used=0;
    const bool ok=LT_MacCtrUpdate(c,p,n,out,n,&used)==0 && used==n;LT_MacCtrFree(c);return ok;
}
bool random(uint8_t *out,uint32_t n){return SecRandomCopyBytes(kSecRandomDefault,n,out)==errSecSuccess;}
}
extern "C" int32_t LT_MacCryptoKeyExport(const LT_CKey *key,uint32_t priv,uint8_t *out,uint32_t cap,uint32_t *written){
 if(written)*written=0;if(out)lt_crypto::wipe(out,std::min<uint32_t>(cap,4096));
 if(!key||!written||priv>1||(!out&&cap))return LT_C_ARGUMENT;if(priv&&!key->privateKey)return LT_C_CRYPTO;
 CFErrorRef error=nullptr;CF der(SecKeyCopyExternalRepresentation(priv?key->key:key->pub,&error));if(error)CFRelease(error);
 if(!der.value)return LT_C_CRYPTO;const auto length=CFDataGetLength(static_cast<CFDataRef>(der.value));if(length<1||length>4096)return LT_C_CRYPTO;
 *written=static_cast<uint32_t>(length);if(!out&&!cap)return LT_C_OK;if(cap<*written)return LT_C_BUFFER;
 std::memcpy(out,CFDataGetBytePtr(static_cast<CFDataRef>(der.value)),*written);return LT_C_OK;
}
extern "C" int32_t LT_MacCryptoKeyGenerate(LT_CKey **out){
 if(out)*out=nullptr;if(!out)return LT_C_ARGUMENT;
 int bits=2048;CF number(CFNumberCreate(kCFAllocatorDefault,kCFNumberIntType,&bits));if(!number.value)return LT_C_MEMORY;
 const void *keys[]={kSecAttrKeyType,kSecAttrKeySizeInBits};const void *values[]={kSecAttrKeyTypeRSA,number.value};
 CF attrs(CFDictionaryCreate(kCFAllocatorDefault,keys,values,2,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks));if(!attrs.value)return LT_C_MEMORY;
 CFErrorRef error=nullptr;CF key(SecKeyCreateRandomKey(static_cast<CFDictionaryRef>(attrs.value),&error));if(error)CFRelease(error);if(!key.value)return LT_C_CRYPTO;
 error=nullptr;CF der(SecKeyCopyExternalRepresentation(static_cast<SecKeyRef>(const_cast<void *>(key.value)),&error));if(error)CFRelease(error);if(!der.value)return LT_C_CRYPTO;
 const auto n=CFDataGetLength(static_cast<CFDataRef>(der.value));if(n<1||n>4096)return LT_C_CRYPTO;
 return LT_MacCryptoKeyImport(CFDataGetBytePtr(static_cast<CFDataRef>(der.value)),static_cast<uint32_t>(n),1,out);
}
