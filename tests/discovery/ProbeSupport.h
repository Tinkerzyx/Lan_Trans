#ifndef LANTRANS_PROBE_SUPPORT_H
#define LANTRANS_PROBE_SUPPORT_H
#include "../../shared/engine/DiscoveryWire.h"
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <memory>
#include <string>
#include <vector>
namespace discovery_test {
inline void check(bool ok,const char *why) { if (!ok) { std::cerr<<"FAIL discovery: "<<why<<'\n'; std::exit(1); } }
inline void ok(int32_t s) { check(s==LT_D_OK,"expected success"); }
using Owner=std::unique_ptr<LT_Discovery,decltype(&LT_DFree)>;
inline LT_DEndpoint endpoint(uint16_t port) { return {{127,0,0,1},port}; }
inline LT_DStats stats(const LT_Discovery *s) { LT_DStats out={}; ok(LT_DStatus(s,&out)); return out; }
inline LT_DContact contact(const LT_Discovery *s,uint32_t i=0) { LT_DContact c={}; ok(LT_DGet(s,i,&c)); return c; }
inline std::vector<LT_DAction> drain(LT_Discovery *s) {
    std::vector<LT_DAction> a(LT_D_ACTIONS); uint32_t n=0; ok(LT_DDrain(s,a.data(),LT_D_ACTIONS,&n)); a.resize(n); return a;
}
inline std::vector<uint8_t> encode(const LT_DEvent &e,uint32_t f) {
    uint32_t n=0; ok(LT_DEncode(&e,f,nullptr,0,&n)); std::vector<uint8_t> out(n); ok(LT_DEncode(&e,f,out.data(),n,&n)); return out;
}
}
#endif
