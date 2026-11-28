#include "IdentityInternal.h"
#include <algorithm>
#include <cstring>
namespace lt_mac_identity {
namespace {
bool space(char c) { return c==' ' || c=='\t' || c=='\r' || c=='\n' || c=='\f' || c=='\v'; }
}
bool normalize(std::string_view input,std::array<uint8_t,32> &out) {
    out.fill(0);
    while(!input.empty() && space(input.front())) input.remove_prefix(1);
    while(!input.empty() && space(input.back())) input.remove_suffix(1);
    if(input.size()>=2 && input.front()=='{' && input.back()=='}') { input.remove_prefix(1); input.remove_suffix(1); }
    const bool hyphen=input.size()==36;
    if(!hyphen && input.size()!=32) return false;
    std::array<uint8_t,32> normalized={}; uint32_t n=0;
    for(size_t i=0;i<input.size();++i) {
        if(hyphen && (i==8 || i==13 || i==18 || i==23)) { if(input[i]!='-') return false; continue; }
        const unsigned char c=static_cast<unsigned char>(input[i]);
        if(c>='0' && c<='9') normalized[n++]=c;
        else if(c>='a' && c<='f') normalized[n++]=c;
        else if(c>='A' && c<='F') normalized[n++]=static_cast<uint8_t>(c-'A'+'a');
        else return false;
    }
    if(n!=32 || std::all_of(normalized.begin(),normalized.end(),[](uint8_t c){return c=='0';}) ||
        std::all_of(normalized.begin(),normalized.end(),[](uint8_t c){return c=='f';})) return false;
    out=normalized; return true;
}
std::array<uint8_t,57> material(const std::array<uint8_t,32> &uuid) {
    constexpr char domain[]="LanTrans/device/macos/v1\n";
    static_assert(sizeof(domain)-1+32==57,"exact identity material length");
    std::array<uint8_t,57> out={};
    std::memcpy(out.data(),domain,sizeof(domain)-1);
    std::copy(uuid.begin(),uuid.end(),out.begin()+sizeof(domain)-1); return out;
}
int32_t readUsing(UuidReader read,Sha256 hash,uint8_t *out,uint32_t capacity,uint32_t *length) {
    if(length) *length=0;
    if(out) std::fill(out,out+std::min<uint32_t>(capacity,LT_MI_TOKEN_BYTES),uint8_t(0));
    if(!length || (!out && capacity) || !read || !hash) return LT_MI_ARGUMENT;
    if(capacity<LT_MI_TOKEN_BYTES) { *length=LT_MI_TOKEN_BYTES; return LT_MI_BUFFER; }
    uint8_t raw[128]={}; uint32_t n=0;
    const int32_t result=read(raw,sizeof(raw),&n);
    if(result!=LT_MI_OK) return result==LT_MI_UUID ? LT_MI_UUID:LT_MI_READ;
    if(!n || n>sizeof(raw)) return LT_MI_UUID;
    std::array<uint8_t,32> uuid={};
    if(!normalize(std::string_view(reinterpret_cast<char *>(raw),n),uuid)) return LT_MI_UUID;
    const auto bytes=material(uuid); uint8_t digest[32]={};
    if(!hash(bytes.data(),static_cast<uint32_t>(bytes.size()),digest)) return LT_MI_HASH;
    std::memcpy(out,"LT3-",4);
    for(uint32_t i=0;i<32;++i) { out[4+i*2]="0123456789abcdef"[digest[i]>>4]; out[5+i*2]="0123456789abcdef"[digest[i]&15]; }
    *length=LT_MI_TOKEN_BYTES; return LT_MI_OK;
}
}
