#include "../../shared/engine/FileWire.h"
#include <cassert>
#include <cstring>
#include <string>
#include <iostream>
int main(){
 for(const auto *s:{"../x","/tmp/x","x/y","x\\y","x:y",".","..","a..b",""})assert(LT_FName(reinterpret_cast<const uint8_t *>(s),static_cast<uint32_t>(std::strlen(s))));
 const std::string name="资料 👋.bin";assert(!LT_FName(reinterpret_cast<const uint8_t *>(name.data()),static_cast<uint32_t>(name.size())));
 uint8_t invalid[]={0xc0,0xaf};assert(LT_FName(invalid,2));uint8_t nul[]={0};assert(LT_FName(nul,1));
 std::string body="123:4:0:900000:"+std::string(64,'a')+":321";LT_FRequest r={};assert(!LT_FRequestParse(reinterpret_cast<const uint8_t *>(body.data()),static_cast<uint32_t>(body.size()),0x60,0x321,&r));assert(r.offer==0x123&&r.file_id==4&&r.key[0]==0xaa);
 for(size_t n=0;n<body.size();++n)assert(LT_FRequestParse(reinterpret_cast<const uint8_t *>(body.data()),static_cast<uint32_t>(n),0x60,0x321,&r));
 body.replace(6,1,"1");assert(LT_FRequestParse(reinterpret_cast<const uint8_t *>(body.data()),static_cast<uint32_t>(body.size()),0x60,0x321,&r));assert(r.offer==0);
 LT_FMeta m={};m.size=17;m.mtime=0x123;m.name_length=static_cast<uint32_t>(name.size());std::memcpy(m.name,name.data(),name.size());std::string header="0000:"+name+":000000011:1:14=123:";char len[5];std::snprintf(len,sizeof(len),"%04x",static_cast<unsigned>(header.size()));header.replace(0,4,len);assert(!LT_FHeaderCheck(reinterpret_cast<const uint8_t *>(header.data()),static_cast<uint32_t>(header.size()),&m));for(size_t n=0;n<header.size();++n)assert(LT_FHeaderCheck(reinterpret_cast<const uint8_t *>(header.data()),static_cast<uint32_t>(n),&m));++m.size;assert(LT_FHeaderCheck(reinterpret_cast<const uint8_t *>(header.data()),static_cast<uint32_t>(header.size()),&m));
 m.size=UINT64_C(0x100000000);header="0000:"+name+":100000000:1:14=123:";std::snprintf(len,sizeof(len),"%04x",static_cast<unsigned>(header.size()));header.replace(0,4,len);assert(!LT_FHeaderCheck(reinterpret_cast<const uint8_t *>(header.data()),static_cast<uint32_t>(header.size()),&m));
 LT_FGrant grant={};LT_FRequest req={};req.offer=123;req.file_id=42;req.packet=1000;req.mode=0x62;
 assert(!LT_FGrantBegin(&grant,1,88,123,42,50));assert(LT_FGrantBegin(&grant,2,99,1,2,51));assert(LT_FGrantAuthorize(&grant,&req,2,88,51));assert(LT_FGrantAuthorize(&grant,&req,1,89,51));assert(LT_FGrantAuthorize(&grant,&req,1,88,49));req.file_id=43;assert(LT_FGrantAuthorize(&grant,&req,1,88,51));req.file_id=42;assert(!LT_FGrantAuthorize(&grant,&req,1,88,51));assert(LT_FGrantAuthorize(&grant,&req,1,88,52));LT_FGrantEnd(&grant);
 assert(LT_FGrantBegin(&grant,1,89,123,42,60));assert(!LT_FGrantBegin(&grant,1,89,124,42,60));assert(LT_FGrantAuthorize(&grant,&req,1,89,61));req.offer=124;req.packet=12;assert(LT_FGrantAuthorize(&grant,&req,1,89,120060));assert(!LT_FGrantAuthorize(&grant,&req,1,89,62));LT_FGrantEnd(&grant);
 for(uint32_t i=2;i<LT_F_OFFERS;++i){assert(!LT_FGrantBegin(&grant,1,100+i,124+i,42,100));LT_FGrantEnd(&grant);}assert(LT_FGrantBegin(&grant,1,9999,90000,42,101));assert(!LT_FGrantBegin(&grant,2,1,123,42,0));LT_FGrantEnd(&grant);
 LT_FMeta image={};const char *png="picture.PNG";image.size=1;image.attribute=1|LT_F_IMAGE;image.name_length=11;std::memcpy(image.name,png,11);assert(!LT_FImageValid(&image));image.attribute=1;assert(LT_FImageValid(&image));image.attribute=1|LT_F_IMAGE;image.size=0;assert(LT_FImageValid(&image));image.size=LT_F_IMAGE_LIMIT+1;assert(LT_FImageValid(&image));
 std::cout<<"PASS strict file UTF8 basename, request offset/replay/key, continuous-stream header size/name/type checks\n";
}
