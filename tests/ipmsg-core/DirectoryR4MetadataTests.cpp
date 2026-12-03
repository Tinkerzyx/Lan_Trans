#include "CoreDirectoryStream.h"
#include <cassert>
#include <cstdio>
#include <vector>
#include <string>
static std::vector<uint8_t> header(const std::string &name,unsigned size,unsigned type){char fields[128];snprintf(fields,sizeof(fields),":%x:%x:14=%x:16=%x:",size,type,1793099819u,1793099818u);std::string s="0000:"+name+fields;char n[5];snprintf(n,sizeof(n),"%04x",unsigned(s.size()));s.replace(0,4,n);return {s.begin(),s.end()};}
int main(){
 for(unsigned size:{0u,81920u}){auto h=header("sample-dir1",size,2);LT_ICDirectoryHeader parsed{};auto status=LT_ICDirectoryHeaderRead(h.data(),uint32_t(h.size()),&parsed);assert((status==0)==(size==0));printf("actual adapter: directory size=%u result=%d\n",size,status);}
 auto file=header(std::string(28,'a'),1208,1);LT_ICDirectoryHeader parsed{};assert(!LT_ICDirectoryHeaderRead(file.data(),uint32_t(file.size()),&parsed)&&parsed.size==1208);
 for(unsigned size:{0u,81920u}){lt_directory::Stream stream("root");auto feed=[&](const std::vector<uint8_t>&b){lt_directory::Stream::Event e;return stream.feed(b.data(),uint32_t(b.size()),e);};assert(!feed(header("root",0,2)));auto result=feed(header("sample-dir1",size,2));if(size){assert(result&&stream.error()==13);puts("actual Stream: nonzero directory rejected error13");}else{assert(!result);assert(!feed(file));assert(!feed(std::vector<uint8_t>(1208,'x')));assert(!feed(header(".",0,3)));assert(!feed(header(".",0,3)));assert(!stream.finish());puts("actual Stream: legal anonymous directory +1208-byte file completed");}}
}
