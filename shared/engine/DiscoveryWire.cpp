#include "DiscoveryWire.h"
#include "DiscoveryInternal.h"
#include "WirePacket.h"
#include "IPDict.h"
#include <cstring>
#include <memory>
#include <new>
#include <string>
#include <vector>
namespace {
using Dict=std::unique_ptr<LT_IPContainer,decltype(&LT_IPFree)>;
constexpr uint32_t utf8=0x00800000, caputf8=0x01000000, advertised=utf8|caputf8;
const uint8_t *ptr(const std::string &s) { return reinterpret_cast<const uint8_t *>(s.data()); }
std::string value(const uint8_t *p, LT_WireSpan s) { return std::string(reinterpret_cast<const char *>(p+s.offset),s.length); }
bool get(const LT_IPContainer *c,const char *key,LT_IPBytes &value) {
    uint32_t i=0; LT_IPBytes unused={};
    return LT_IPFind(c,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),&i)==0 && LT_IPEntry(c,i,&unused,&value)==0;
}
bool number(const LT_IPContainer *c,const char *key,uint32_t &value) {
    uint32_t i=0; int64_t n=0;
    if (LT_IPFind(c,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),&i) || LT_IPInt(c,i,&n) || n<0 || n>UINT32_MAX) return false;
    value=static_cast<uint32_t>(n); return true;
}
bool copyText(const std::string &text,uint8_t *dest,uint32_t &n) {
    if (!lt_discovery::text(ptr(text),static_cast<uint32_t>(text.size()))) return false;
    n=static_cast<uint32_t>(text.size()); std::memcpy(dest,text.data(),text.size()); return true;
}
bool ascii(const std::string &s) { for (uint8_t c:s) if (c>=128) return false; return true; }
int32_t decode(const uint8_t *bytes,uint32_t n,const LT_DEndpoint &source,LT_DEvent &out) {
    LT_DEvent e={}; e.source=source;
    std::string token,host,name;
    if (n>=4 && std::memcmp(bytes,"IP2:",4)==0) {
        LT_IPContainer *raw=nullptr; uint32_t used=0;
        const int32_t parsed=LT_IPParse(bytes,n,LT_IP_FRAME,&raw,&used);
        Dict c(raw,LT_IPFree);
        if (parsed) return parsed==LT_IP_MEMORY ? LT_D_MEMORY:LT_D_INVALID;
        if (used!=n) return LT_D_INVALID;
        LT_IPBytes v={};
        for (const char *key:{"EB","EK","EI","EF","SIGN","PUBE","PUBN","EC"})
            if (get(c.get(),key,v)) return LT_D_UNSUPPORTED;
        uint32_t version=0,flags=0,status=0;
        if (!number(c.get(),"VER",version) || !number(c.get(),"PKT",e.packet) ||
            !number(c.get(),"CMD",e.mode) || !number(c.get(),"FLG",flags)) return LT_D_INVALID;
        if (version!=3 || e.mode<1 || e.mode>4) return LT_D_UNSUPPORTED;
        if (get(c.get(),"STAT",v) && !number(c.get(),"STAT",status)) return LT_D_INVALID;
        e.options=flags|status;
        if (e.options&0x00400000) return LT_D_UNSUPPORTED;
        if (!get(c.get(),"UID",v) || v.length!=68) return LT_D_INVALID;
        token.assign(reinterpret_cast<const char *>(v.data),v.length);
        if (!get(c.get(),"HID",v)) return LT_D_INVALID;
        if (v.length) host.assign(reinterpret_cast<const char *>(v.data),v.length);
        if (get(c.get(),"NCK",v) && v.length) name.assign(reinterpret_cast<const char *>(v.data),v.length);
    } else {
        LT_WirePacket packet={};
        if (LT_WireParseV1(bytes,n,&packet)) return LT_D_INVALID;
        e.mode=packet.command&255; e.options=packet.command&~uint32_t(255); e.packet=packet.sequence;
        if (e.mode<1 || e.mode>4 || (e.options&0x00400000)) return LT_D_UNSUPPORTED;
        token=value(bytes,packet.user); host=value(bytes,packet.host); name=value(bytes,packet.body);
        bool utf8host=(e.options&utf8)!=0, utf8name=utf8host;
        if ((e.options&caputf8) && packet.extension.length) {
            std::string extension=value(bytes,packet.extension), metadata;
            if (extension[0]=='\n') metadata=extension;
            else { const auto zero=extension.find('\0'); if (zero!=std::string::npos) metadata=extension.substr(zero+1); }
            if (!metadata.empty()) {
                if (metadata[0]!='\n' || metadata.find('\0')!=std::string::npos) return LT_D_INVALID;
                bool un=false,hn=false,nn=false;
                size_t pos=1;
                while (pos<metadata.size()) {
                    auto end=metadata.find('\n',pos); if (end==std::string::npos) end=metadata.size();
                    const std::string line=metadata.substr(pos,end-pos);
                    if (line.rfind("UN:",0)==0) { if (un) return LT_D_INVALID; token=line.substr(3); un=true; }
                    else if (line.rfind("HN:",0)==0) { if (hn) return LT_D_INVALID; host=line.substr(3); hn=true; utf8host=true; }
                    else if ((e.mode==1 || e.mode==4) && line.rfind("NN:",0)==0) {
                        if (nn) return LT_D_INVALID; name=line.substr(3); nn=true; utf8name=true;
                    } else if (line.rfind("IP:",0)==0) return LT_D_UNSUPPORTED;
                    pos=end+1;
                }
            }
        }
        if ((!utf8host && !ascii(host)) || (!utf8name && !ascii(name))) return LT_D_UNSUPPORTED;
    }
    if (!lt_discovery::token(ptr(token),static_cast<uint32_t>(token.size())) ||
        !copyText(host,e.host,e.host_length) || !copyText(name,e.name,e.name_length)) return LT_D_INVALID;
    std::memcpy(e.token,token.data(),68);
    if (LT_DValidEvent(&e)) return LT_D_INVALID;
    out=e; return LT_D_OK;
}
int32_t encode(const LT_DEvent &e,uint32_t f,std::vector<uint8_t> &wire) {
    if (f==LT_D_V1) {
        const std::string token(reinterpret_cast<const char *>(e.token),68);
        const std::string host(reinterpret_cast<const char *>(e.host),e.host_length);
        if (host.empty() || host.find(':')!=std::string::npos) return LT_D_INVALID;
        std::string s="1:"+std::to_string(e.packet)+":"+token+":"+host+":"+std::to_string(e.mode|advertised)+":";
        s.append(reinterpret_cast<const char *>(e.name),e.name_length); s+='\0'; wire.assign(s.begin(),s.end()); return LT_D_OK;
    }
    if (f!=LT_D_IPDICT) return LT_D_UNSUPPORTED;
    LT_IPContainer *raw=nullptr; if (LT_IPCreate(LT_IP_DICT,&raw)) return LT_D_MEMORY;
    Dict c(raw,LT_IPFree);
    auto putInt=[&](const char *key,int64_t n) { return LT_IPPutInt(c.get(),reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),n)==0; };
    auto putBytes=[&](const char *key,const uint8_t *p,uint32_t n) { return LT_IPPutBytes(c.get(),reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),p,n)==0; };
    if (!putInt("VER",3) || !putInt("PKT",e.packet) || !putBytes("UID",e.token,68) ||
        !putBytes("HID",e.host,e.host_length) || !putInt("CMD",e.mode) || !putInt("FLG",advertised) ||
        !putBytes("NCK",e.name,e.name_length) || !putInt("STAT",advertised)) return LT_D_MEMORY;
    uint32_t n=0; if (LT_IPPack(c.get(),LT_IP_FRAME,nullptr,0,&n)) return LT_D_INVALID;
    wire.resize(n); return LT_IPPack(c.get(),LT_IP_FRAME,wire.data(),n,&n)==0 ? LT_D_OK:LT_D_INVALID;
}
}
extern "C" int32_t LT_DDecode(const uint8_t *p,uint32_t n,const LT_DEndpoint *source,LT_DEvent *out) {
    if (out) *out={};
    if (!out || !source || !p || !n || n>LT_D_DATAGRAM || !lt_discovery::endpoint(*source)) return LT_D_INVALID;
    try { return decode(p,n,*source,*out); }
    catch (const std::bad_alloc &) { return LT_D_MEMORY; } catch (...) { return LT_D_INVALID; }
}
extern "C" int32_t LT_DEncode(const LT_DEvent *e,uint32_t f,uint8_t *p,uint32_t capacity,uint32_t *n) {
    if (n) *n=0;
    if (!n || LT_DValidEvent(e) || (!p && capacity)) return LT_D_INVALID;
    try {
        std::vector<uint8_t> wire; const int32_t status=encode(*e,f,wire); if (status) return status;
        if (wire.size()>LT_D_DATAGRAM) return LT_D_LIMIT;
        const uint32_t size=static_cast<uint32_t>(wire.size());
        if (!p && !capacity) { *n=size; return LT_D_OK; }
        if (size>capacity) { *n=size; return LT_D_BUFFER; }
        std::memcpy(p,wire.data(),size); *n=size; return LT_D_OK;
    } catch (const std::bad_alloc &) { return LT_D_MEMORY; } catch (...) { return LT_D_INVALID; }
}
