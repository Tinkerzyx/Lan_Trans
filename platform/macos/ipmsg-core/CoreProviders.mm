#include "CoreProviders.h"
#include "CoreFileContext.h"
#include "LanTransIPCore.h"
#include "../MacIdentity.h"
#include "../ChatStore.h"
#include <array>
#include <algorithm>
#include <cstring>
#include <memory>
struct LT_ICProviders {
    std::array<uint8_t,68> identity{};
    std::unique_ptr<lt_chat::Store> store;
    uint32_t fileKeysActive=0;
};
int32_t LT_ICProvidersCreate(LT_ICProviders **out,const char **reason) {
    if(reason)*reason="providers_failed";
    if(!out) return LT_IC_ARGUMENT;
    *out=nullptr;
#ifdef LANTRANS_IPCORE_TESTING
    // Test executables must not accidentally read the real machine or store.
    return LT_IC_NOT_READY;
#else
    try {
        auto value=std::make_unique<LT_ICProviders>(); uint32_t length=0;
        if(LT_MacIdentityRead(value->identity.data(),68,&length)!=LT_MI_OK || length!=68){if(reason)*reason="identity_failed";return LT_IC_ERROR;}
        value->store=std::make_unique<lt_chat::Store>(lt_chat::productionStorePath());
        *out=value.release(); if(reason)*reason=nullptr;return LT_IC_OK;
    } catch (const lt_chat::StoreError &error) { if(reason)*reason=error.code;return LT_IC_ERROR; } catch (...) { return LT_IC_ERROR; }
#endif
}
void LT_ICProvidersFree(LT_ICProviders *value) { delete value; }
const uint8_t *LT_ICProvidersIdentity(const LT_ICProviders *value) { return value?value->identity.data():nullptr; }
int32_t LT_ICProvidersPublicKey(const LT_ICProviders *value,uint8_t *out,uint32_t capacity,uint32_t *length) {
    if(length)*length=0;
    if(!value || !length || (!out&&capacity)) return LT_IC_ARGUMENT;
    try {
        auto bytes=lt_chat::exportPublic(value->store->ownKey.get());
        *length=static_cast<uint32_t>(bytes.size());
        if(capacity<bytes.size())return LT_IC_BUFFER;
        std::memcpy(out,bytes.data(),bytes.size());return LT_IC_OK;
    }catch(...){if(length)*length=0;return LT_IC_ERROR;}
}
namespace {
void clearOutput(uint8_t *out,uint32_t capacity,uint32_t *length) {
    if(length)*length=0;if(out&&capacity)std::memset(out,0,std::min(capacity,uint32_t(LT_C_MAX_FRAME)));
}
bool validPeer(const uint8_t *peer,uint32_t length) {
    if(!peer||length!=68||std::memcmp(peer,"LT3-",4))return false;
    for(uint32_t i=4;i<68;++i)if(!((peer[i]>='0'&&peer[i]<='9')||(peer[i]>='a'&&peer[i]<='f')))return false;
    return true;
}
int32_t peerKey(LT_ICProviders *value,const uint8_t *peer,uint32_t pn,const uint8_t *der,uint32_t dn,
                lt_chat::Key &key,std::vector<uint8_t> &bytes,std::string &token) {
    if(!value||!validPeer(peer,pn)||!der||!dn||dn>4096||!std::memcmp(peer,value->identity.data(),68))return LT_IC_ARGUMENT;
    LT_CKey *raw=nullptr;
    if(LT_MacCryptoKeyImport(der,dn,0,&raw)!=LT_C_OK)return LT_IC_ARGUMENT;
    key.reset(raw);bytes.assign(der,der+dn);token.assign(reinterpret_cast<const char *>(peer),pn);
    if(bytes==lt_chat::exportPublic(value->store->ownKey.get()))return LT_IC_ARGUMENT;
    return LT_IC_OK;
}
}
struct LT_ICFileKeys {
    LT_ICProviders *owner;
    lt_chat::Key peer{nullptr,LT_MacCryptoKeyFree};
};
static int32_t fileKeys(bool shared,LT_ICProviders *value,const uint8_t *peer,uint32_t pn,const uint8_t *der,uint32_t dn,LT_ICFileKeys **out){
    if(!out)return LT_IC_ARGUMENT;*out=nullptr;if(!value)return LT_IC_ARGUMENT;
    if(value->fileKeysActive>=(shared?3u:1u))return LT_IC_BUSY;
    try{
        auto context=std::make_unique<LT_ICFileKeys>();std::vector<uint8_t> bytes;std::string token;
        int32_t result=peerKey(value,peer,pn,der,dn,context->peer,bytes,token);if(result)return result;
        if(!value->store->check(token,bytes))return LT_IC_NOT_READY;
        context->owner=value;++value->fileKeysActive;*out=context.release();return LT_IC_OK;
    }catch(...){return LT_IC_ERROR;}
}
int32_t LT_ICProvidersFileKeys(LT_ICProviders *v,const uint8_t *p,uint32_t pn,const uint8_t *d,uint32_t dn,LT_ICFileKeys **out){return fileKeys(false,v,p,pn,d,dn,out);}
int32_t LT_ICProvidersSharedFileKeys(LT_ICProviders *v,const uint8_t *p,uint32_t pn,const uint8_t *d,uint32_t dn,LT_ICFileKeys **out){return fileKeys(true,v,p,pn,d,dn,out);}
const LT_CKey *LT_ICFileOwnKey(const LT_ICFileKeys *c){return c?c->owner->store->ownKey.get():nullptr;}
const LT_CKey *LT_ICFilePeerKey(const LT_ICFileKeys *c){return c?c->peer.get():nullptr;}
void LT_ICFileKeysFree(LT_ICFileKeys *c){if(c&&c->owner->fileKeysActive)--c->owner->fileKeysActive;delete c;}
int32_t LT_ICProvidersCheckPeer(LT_ICProviders *value,const uint8_t *peer,uint32_t pn,const uint8_t *der,uint32_t dn,
                               uint32_t *state,uint8_t *out,uint32_t capacity,uint32_t *length) {
    clearOutput(out,std::min(capacity,uint32_t(64)),length);if(state)*state=0;
    if(!state||!length||(!out&&capacity))return LT_IC_ARGUMENT;
    try {
        lt_chat::Key key(nullptr,LT_MacCryptoKeyFree);std::vector<uint8_t> bytes;std::string token;
        auto status=peerKey(value,peer,pn,der,dn,key,bytes,token);if(status)return status;
        const auto pinned=value->store->check(token,bytes);const auto digest=lt_chat::fingerprint(bytes);
        *length=64;if(capacity<64)return LT_IC_BUFFER;
        std::memcpy(out,digest.data(),64);*state=static_cast<uint32_t>(pinned);return LT_IC_OK;
    } catch(...){clearOutput(out,std::min(capacity,uint32_t(64)),length);return LT_IC_ERROR;}
}
int32_t LT_ICProvidersConfirmPeer(LT_ICProviders *value,const uint8_t *peer,uint32_t pn,const uint8_t *der,uint32_t dn,
                                 const uint8_t *fingerprint,uint32_t fn) {
    if(!fingerprint||fn!=64)return LT_IC_ARGUMENT;
    try {
        lt_chat::Key key(nullptr,LT_MacCryptoKeyFree);std::vector<uint8_t> bytes;std::string token;
        auto status=peerKey(value,peer,pn,der,dn,key,bytes,token);if(status)return status;
        const auto digest=lt_chat::fingerprint(bytes);
        if(std::memcmp(fingerprint,digest.data(),64))return LT_IC_ARGUMENT;
        value->store->accept(token,bytes);return LT_IC_OK;
    } catch(...){return LT_IC_ERROR;}
}
int32_t LT_ICProvidersTransform(LT_ICProviders *value,uint32_t operation,const uint8_t *peer,uint32_t pn,
                               const uint8_t *der,uint32_t dn,const uint8_t *frame,uint32_t n,
                               uint8_t *out,uint32_t capacity,uint32_t *length) {
    clearOutput(out,capacity,length);
    if(!value||!length||(!out&&capacity)||!frame||!n||n>LT_C_MAX_FRAME||capacity>LT_C_MAX_FRAME||operation<LT_IC_SIGN||operation>LT_IC_OPEN)return LT_IC_ARGUMENT;
    try {
        lt_chat::Key key(nullptr,LT_MacCryptoKeyFree);int32_t status=LT_C_ARGUMENT;
        if(operation==LT_IC_SIGN){
            if(peer||pn||der||dn)return LT_IC_ARGUMENT;
            status=LT_CSign(value->store->ownKey.get(),frame,n,out,capacity,length);
        }else{
            std::vector<uint8_t> bytes;std::string token;
            const auto checked=peerKey(value,peer,pn,der,dn,key,bytes,token);if(checked)return checked;
            if(!value->store->check(token,bytes))return LT_IC_NOT_READY;
            if(operation==LT_IC_VERIFY)status=LT_CVerify(key.get(),frame,n,out,capacity,length);
            else if(operation==LT_IC_SEAL)status=LT_CSeal(value->store->ownKey.get(),key.get(),frame,n,out,capacity,length);
            else status=LT_COpen(value->store->ownKey.get(),key.get(),frame,n,out,capacity,length);
        }
        if(status==LT_C_BUFFER||(status==LT_C_OK&&capacity<*length))return LT_IC_BUFFER;
        if(status==LT_C_OK)return LT_IC_OK;
        clearOutput(out,capacity,length);
        return status==LT_C_ARGUMENT?LT_IC_ARGUMENT:status==LT_C_LIMIT?LT_IC_LIMIT:LT_IC_ERROR;
    } catch(...){clearOutput(out,capacity,length);return LT_IC_ERROR;}
}
int32_t LT_ICProvidersPublicAnswer(const LT_ICProviders *value,uint8_t *out,uint32_t cap,uint32_t *n){
    // Reuse the existing full suite: Windows requires PACKETNO_IV to request
    // encrypted file bodies; both legacy CBC encodings are already supported.
    if(n)*n=0;if(!value||!n||(!out&&cap))return LT_IC_ARGUMENT;
    try{auto answer=lt_chat::publicAnswer(value->store->ownKey.get(),0x41d00004);*n=(uint32_t)answer.size();if(cap<answer.size())return LT_IC_BUFFER;memcpy(out,answer.data(),answer.size());return LT_IC_OK;}catch(...){if(n)*n=0;return LT_IC_ERROR;}
}
int32_t LT_ICProvidersDecodeAnswer(const uint8_t *p,uint32_t length,uint8_t *out,uint32_t cap,uint32_t *n){
    if(n)*n=0;if(!p||!length||length>1024||!n||(!out&&cap))return LT_IC_ARGUMENT;
    try{auto key=lt_chat::parsePublicAnswer(p,length);auto der=lt_chat::exportPublic(key.get());*n=(uint32_t)der.size();if(cap<der.size())return LT_IC_BUFFER;memcpy(out,der.data(),der.size());return LT_IC_OK;}catch(...){if(n)*n=0;return LT_IC_ERROR;}
}
int32_t LT_ICProvidersDecodeAnswerCapabilities(const uint8_t *p,uint32_t length,uint8_t *out,uint32_t cap,uint32_t *n,uint32_t *capabilities){
 if(n)*n=0;if(capabilities)*capabilities=0;if(!p||!length||length>1024||!n||!capabilities||(!out&&cap))return LT_IC_ARGUMENT;
 try{uint32_t declared=0;auto key=lt_chat::parsePublicAnswer(p,length,&declared);auto der=lt_chat::exportPublic(key.get());*n=(uint32_t)der.size();if(cap<der.size())return LT_IC_BUFFER;memcpy(out,der.data(),der.size());*capabilities=declared;return LT_IC_OK;}catch(...){if(n)*n=0;return LT_IC_ERROR;}
}
int32_t LT_ICProvidersValidRequest(const uint8_t *p,uint32_t n){return lt_chat::publicRequestSupported(p,n)?LT_IC_OK:LT_IC_ARGUMENT;}
struct LT_ICChat {
    lt_chat::Key peer{nullptr,LT_MacCryptoKeyFree};
    std::unique_ptr<LT_Chat,decltype(&LT_ChatFree)> chat{nullptr,LT_ChatFree};
};
int32_t LT_ICProvidersCreateChat(LT_ICProviders *value,const uint8_t *peer,uint32_t pn,const uint8_t *der,uint32_t dn,
                               const uint8_t *host,uint32_t hn,const LT_DEndpoint *endpoint,uint32_t start,uint64_t now,LT_ICChat **out) {
    if(out)*out=nullptr;if(!out)return LT_IC_ARGUMENT;
    try {
        auto context=std::make_unique<LT_ICChat>();std::vector<uint8_t> bytes;std::string token;
        auto status=peerKey(value,peer,pn,der,dn,context->peer,bytes,token);if(status)return status;
        if(!value->store->check(token,bytes))return LT_IC_NOT_READY;
        LT_Chat *raw=nullptr;
        status=LT_ChatCreate(value->identity.data(),68,peer,pn,host,hn,endpoint,value->store->ownKey.get(),context->peer.get(),start,now,&raw);
        if(status!=LT_C_OK)return status==LT_C_ARGUMENT?LT_IC_ARGUMENT:LT_IC_ERROR;
        context->chat.reset(raw);*out=context.release();return LT_IC_OK;
    }catch(...){return LT_IC_ERROR;}
}
LT_Chat *LT_ICChatState(LT_ICChat *context){return context?context->chat.get():nullptr;}
void LT_ICChatFree(LT_ICChat *context){delete context;}
#ifdef LANTRANS_IPCORE_TESTING
int32_t LT_ICProvidersCreateTest(const uint8_t *path,uint32_t length,LT_ICProviders **out,const char **reason) {
    if(reason)*reason="providers_failed";
    if(out)*out=nullptr;
    if(!out||!path||!length||length>4096||std::memchr(path,0,length))return LT_IC_ARGUMENT;
    try {
        auto value=std::make_unique<LT_ICProviders>();
        const std::string token="LT3-"+std::string(64,'a');
        std::memcpy(value->identity.data(),token.data(),68);
        value->store=std::make_unique<lt_chat::Store>(std::string(reinterpret_cast<const char *>(path),length));
        *out=value.release(); if(reason)*reason=nullptr;return LT_IC_OK;
    }catch(const lt_chat::StoreError &error){if(reason)*reason=error.code;return LT_IC_ERROR;}catch(...){return LT_IC_ERROR;}
}
#endif
