#ifndef LANTRANS_DISCOVERY_INTERNAL_H
#define LANTRANS_DISCOVERY_INTERNAL_H
#include "Discovery.h"
#include <cstring>
namespace lt_discovery {
inline bool token(const uint8_t *p, uint32_t n) {
    if (!p || n != 68 || std::memcmp(p, "LT3-", 4)) return false;
    for (uint32_t i=4; i<68; ++i) if (!((p[i]>='0' && p[i]<='9') || (p[i]>='a' && p[i]<='f'))) return false;
    return true;
}
inline bool endpoint(const LT_DEndpoint &e) { return e.port && e.address[0] && e.address[0]<224; }
inline bool same(const LT_DEndpoint &a, const LT_DEndpoint &b) {
    return a.port==b.port && std::memcmp(a.address,b.address,4)==0;
}
inline bool text(const uint8_t *p, uint32_t n) {
    if (n>LT_D_TEXT || (!p && n)) return false;
    for (uint32_t i=0; i<n;) {
        const uint8_t c=p[i++];
        if (!c) return false;
        if (c<128) continue;
        uint32_t need=0, v=0, minimum=0;
        if (c>=0xc2 && c<=0xdf) { need=1; v=c&31; minimum=0x80; }
        else if (c>=0xe0 && c<=0xef) { need=2; v=c&15; minimum=0x800; }
        else if (c>=0xf0 && c<=0xf4) { need=3; v=c&7; minimum=0x10000; }
        else return false;
        if (need>n-i) return false;
        while (need--) { if ((p[i]&0xc0)!=0x80) return false; v=(v<<6)|(p[i++]&63); }
        if (v<minimum || v>0x10ffff || (v>=0xd800 && v<=0xdfff)) return false;
    }
    return true;
}
}
#endif
