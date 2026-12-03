#include "CoreDirectoryStream.h"
#include <cstdio>
#include <vector>
#include <string>
static std::vector<uint8_t> frame(const std::string &body){std::string s="0000:"+body;char n[5];snprintf(n,sizeof(n),"%04x",unsigned(s.size()));s.replace(0,4,n);return {s.begin(),s.end()};}
int main(){
 for(unsigned count:{4094u,4095u,4096u,53852u,60000u}){
  lt_directory::Stream stream("root");
  auto feed=[&](const std::string &body){auto bytes=frame(body);lt_directory::Stream::Event e;return !stream.feed(bytes.data(),uint32_t(bytes.size()),e)&&e.consumed==bytes.size();};
  if(!feed("root:0:2:"))return 1;
  for(unsigned i=0;i<count;i++)if(!feed("f"+std::to_string(i)+":0:1:")){printf("REJECT root+%u children at child %u\n",count,i+1);return 1;}
  if(!feed(".:0:3:")||stream.finish())return 1;
 }
 puts("PASS old 4096 boundary and 53852/60000 children via actual parser");
}
