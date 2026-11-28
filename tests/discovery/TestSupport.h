#ifndef LANTRANS_DISCOVERY_TEST_SUPPORT_H
#define LANTRANS_DISCOVERY_TEST_SUPPORT_H
#include "ProbeSupport.h"
namespace discovery_test {
// Dedicated test-only identities. No environment or production override exists.
inline std::string token(uint32_t id) {
    std::string s="LT3-"+std::string(64,'0');
    for (uint32_t i=0;i<8;++i) { s[67-i]="0123456789abcdef"[id&15]; id>>=4; } return s;
}
inline LT_DEvent event(uint32_t id,uint32_t mode=1,uint16_t port=30001,uint32_t packet=1,const std::string &name=u8"同名设备 👋") {
    LT_DEvent e={}; e.mode=mode; e.packet=packet; e.source=endpoint(port);
    const std::string t=token(id),host="TEST-HOST"; std::memcpy(e.token,t.data(),68);
    check(name.size()<=LT_D_TEXT,"test name bound");
    std::memcpy(e.name,name.data(),name.size()); e.name_length=static_cast<uint32_t>(name.size());
    std::memcpy(e.host,host.data(),host.size()); e.host_length=static_cast<uint32_t>(host.size()); return e;
}
inline Owner create(uint64_t start=0,uint32_t local=1) {
    const auto t=token(local); LT_Discovery *s=nullptr;
    ok(LT_DCreate(reinterpret_cast<const uint8_t *>(t.data()),68,start,&s)); return Owner(s,LT_DFree);
}
}
#endif
