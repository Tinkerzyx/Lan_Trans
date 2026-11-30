#include "CoreProviders.h"
#include "LanTransIPCore.h"
#include "../MacIdentity.h"
#include "../ChatStore.h"
#include <array>
#include <cstring>
#include <memory>
struct LT_ICProviders {
    std::array<uint8_t,68> identity{};
    std::unique_ptr<lt_chat::Store> store;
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
