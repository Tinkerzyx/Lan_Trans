#include "../../platform/macos/IdentityInternal.h"
#include <CommonCrypto/CommonDigest.h>
#include <algorithm>
#include <cstring>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>
namespace {
void check(bool condition,const char *why) { if(!condition) { std::cerr<<"FAIL identity: "<<why<<'\n'; std::exit(1); } }
std::string input;
int32_t readResult=LT_MI_OK;
uint32_t calls=0;
int32_t readSynthetic(uint8_t *out,uint32_t cap,uint32_t *n) {
    ++calls; *n=static_cast<uint32_t>(input.size());
    if(readResult) return readResult;
    if(input.size()<=cap)std::memcpy(out,input.data(),input.size());
    return LT_MI_OK;
}
bool hash(const uint8_t *bytes,uint32_t n,uint8_t *out) {return CC_SHA256(bytes,n,out)!=nullptr;}
bool failHash(const uint8_t *,uint32_t,uint8_t *) {return false;}
void cleared(const uint8_t *out,uint32_t n) {for(uint32_t i=0;i<n;++i)check(out[i]==0,"failure clears output");}
}
int main(int argc,char **argv) {
    check(argc==2,"fixture path required");
    const std::string normalized="00112233445566778899aabbccddeeff";
    for(const auto &text:{normalized,std::string("00112233-4455-6677-8899-AABBCCDDEEFF"),std::string(" \t{00112233-4455-6677-8899-AABBCCDDEEFF}\r\n"),"{"+normalized+"}"}) {
        std::array<uint8_t,32> out={}; check(lt_mac_identity::normalize(text,out),"accepted UUID syntax");
        check(std::string(out.begin(),out.end())==normalized,"canonical lowercase hex");
    }
    std::vector<std::string> invalid={"",std::string(32,'0'),std::string(32,'F'),"{}","{ "+normalized+" }",normalized+"-",normalized.substr(1),"-"+normalized,"001122334-455-6677-8899-aabbccddeeff",normalized+"g","{"+normalized,normalized+"}","{{"+normalized+"}}",normalized.substr(0,16)+" "+normalized.substr(17),normalized+std::string(1,'\0'),"\xc2\xa0"+normalized};
    for(uint32_t i=0;i<32;++i) {auto s=normalized;s[i]='g';invalid.push_back(s);}
    for(const auto &text:invalid) {
        std::array<uint8_t,32> out; out.fill(0xcc); check(!lt_mac_identity::normalize(text,out),"reject bad UUID"); cleared(out.data(),32);
        input=text; uint8_t token[69]; std::fill(token,token+69,0xcc); uint32_t n=999;
        check(lt_mac_identity::readUsing(readSynthetic,hash,token,68,&n)==LT_MI_UUID && n==0,"bad UUID status");cleared(token,68);check(token[68]==0xcc,"no out-of-capacity writes");
    }
    std::ifstream fixtures(argv[1]); check(fixtures.good(),"vectors open"); std::string line; uint32_t count=0;
    while(std::getline(fixtures,line)) {
        if(line.empty() || line[0]=='#')continue;
        const auto first=line.find(' '),second=line.find(' ',first+1); check(first!=std::string::npos && second!=std::string::npos,"vector syntax");
        input=line.substr(0,first); const auto expectedMaterial=line.substr(first+1,second-first-1),expected=line.substr(second+1);
        std::array<uint8_t,32> uuid={};check(lt_mac_identity::normalize(input,uuid),"vector UUID");const auto material=lt_mac_identity::material(uuid);
        std::string hex;for(uint8_t c:material){hex+="0123456789abcdef"[c>>4];hex+="0123456789abcdef"[c&15];}
        check(hex==expectedMaterial && material.size()==57 && material.back()!='\n' && material.back()!=0,"exact material bytes and no terminal separator");
        uint8_t token[69];std::fill(token,token+69,0xcc);uint32_t n=0;
        check(lt_mac_identity::readUsing(readSynthetic,hash,token,68,&n)==0 && n==68,"derive vector");
        check(std::string(reinterpret_cast<char *>(token),68)==expected && token[68]==0xcc,"independent SHA256 vector, no terminator");++count;
    }
    check(count==2,"all independent vectors");
    input=normalized;
    uint8_t out[69];uint32_t n=999;
    for(uint32_t capacity:{0u,1u,67u}) {
        std::fill(out,out+69,0xcc);calls=0;
        check(lt_mac_identity::readUsing(readSynthetic,hash,out,capacity,&n)==LT_MI_BUFFER && n==68 && calls==0,"short buffer no I/O");cleared(out,capacity);check(out[capacity]==0xcc,"short buffer boundary");
    }
    check(lt_mac_identity::readUsing(readSynthetic,hash,nullptr,0,&n)==LT_MI_BUFFER && n==68,"size query");
    check(lt_mac_identity::readUsing(readSynthetic,hash,nullptr,68,&n)==LT_MI_ARGUMENT && n==0,"invalid null output");
    std::fill(out,out+69,0xcc);check(lt_mac_identity::readUsing(readSynthetic,hash,out,68,nullptr)==LT_MI_ARGUMENT,"missing length");cleared(out,68);
    for(auto error:{LT_MI_READ,LT_MI_UUID}) {
        readResult=error;std::fill(out,out+69,0xcc);n=999;
        check(lt_mac_identity::readUsing(readSynthetic,hash,out,68,&n)==error && n==0,"reader injection");cleared(out,68);
    }
    readResult=0; input=std::string(129,'a');check(lt_mac_identity::readUsing(readSynthetic,hash,out,68,&n)==LT_MI_UUID && n==0,"reader overlength");
    input=normalized;std::fill(out,out+69,0xcc);n=999;
    check(lt_mac_identity::readUsing(readSynthetic,failHash,out,68,&n)==LT_MI_HASH && n==0,"hash failure injection");cleared(out,68);
    std::cout<<"PASS synthetic UUID grammar/rejections, exact domain material, 2 independent SHA256 vectors and buffer/read/hash failure outputs\n";
}
