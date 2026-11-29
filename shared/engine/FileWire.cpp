#include "FileWire.h"

#include <cstring>
#include <string>
#include <vector>
#include <limits>
namespace {
bool utf8(const uint8_t *p,uint32_t n){for(uint32_t i=0;i<n;){auto a=p[i++];if(a<128)continue;uint32_t count=0,code=0,min=0;if(a>=0xc2&&a<=0xdf){count=1;code=a&31;min=0x80;}else if(a>=0xe0&&a<=0xef){count=2;code=a&15;min=0x800;}else if(a>=0xf0&&a<=0xf4){count=3;code=a&7;min=0x10000;}else return false;if(count>n-i)return false;while(count--){auto b=p[i++];if((b&0xc0)!=0x80)return false;code=(code<<6)|(b&63);}if(code<min||code>0x10ffff||(code>=0xd800&&code<=0xdfff))return false;}return true;}

bool number(const std::string &s,uint64_t &v){v=0;if(s.empty()||s.size()>16)return false;for(auto c:s){unsigned n=c>='0'&&c<='9'?c-'0':c>='a'&&c<='f'?c-'a'+10:c>='A'&&c<='F'?c-'A'+10:16;if(n>15||v>(UINT64_MAX-n)/16)return false;v=v*16+n;}return true;}
std::vector<std::string> split(const uint8_t *p,uint32_t n){std::vector<std::string> a;uint32_t start=0;for(uint32_t i=0;i<n;++i)if(p[i]==':'){a.emplace_back(reinterpret_cast<const char *>(p+start),i-start);start=i+1;}a.emplace_back(reinterpret_cast<const char *>(p+start),n-start);return a;}
}
extern "C" int32_t LT_FName(const uint8_t *p,uint32_t n){if(!p||!n||n>255||!utf8(p,n)||(n==1&&p[0]=='.'))return 1;for(uint32_t i=0;i<n;++i){auto c=p[i];if(c<32||c==127||c=='/'||c=='\\'||c==':'||(c=='.'&&i+1<n&&p[i+1]=='.'))return 1;}return 0;}
extern "C" int32_t LT_FRequestParse(const uint8_t *p,uint32_t n,uint32_t mode,uint32_t packet,LT_FRequest *out){if(out)*out={};try{if(!out||!p||!n||n>256||(mode!=0x60&&mode!=0x62)||!packet||packet>INT32_MAX||std::memchr(p,0,n))return 1;auto a=split(p,n);if(a.size()!=(mode==0x60?6u:5u))return 1;uint64_t v[6]={};for(unsigned i=0;i<a.size();++i)if(i!=(mode==0x60?4u:3u)&&!number(a[i],v[i]))return 1;unsigned k=mode==0x60?4:3;if(!v[0]||v[0]>INT32_MAX||v[1]>UINT32_MAX||(mode==0x60&&v[2])||v[k-1]!=0x900000||v[k+1]!=packet||a[k].size()!=64)return 1;LT_FRequest r={};r.offer=static_cast<uint32_t>(v[0]);r.file_id=static_cast<uint32_t>(v[1]);r.packet=packet;r.mode=mode;for(unsigned i=0;i<32;++i){uint64_t b=0;if(!number(a[k].substr(i*2,2),b))return 1;r.key[i]=static_cast<uint8_t>(b);}*out=r;return 0;}catch(...){return 1;}}
extern "C" int32_t LT_FHeaderCheck(const uint8_t *p,uint32_t n,const LT_FMeta *m){try{if(!p||!m||n<8||n>8192||std::memchr(p,0,n)||LT_FName(m->name,m->name_length))return 1;auto a=split(p,n);uint64_t len=0,size=0,attr=0;if(a.size()<5||a[0].size()!=4||!number(a[0],len)||len!=n||a[1]!=std::string(reinterpret_cast<const char *>(m->name),m->name_length)||!number(a[2],size)||size!=m->size||!number(a[3],attr)||(attr&255)!=1||!a.back().empty())return 1;for(unsigned i=4;i+1<a.size();++i){auto at=a[i].find('=');uint64_t key=0,value=0;if(at==std::string::npos||!number(a[i].substr(0,at),key)||!number(a[i].substr(at+1),value))return 1;if(key==0x14&&value!=m->mtime)return 1;}return 0;}catch(...){return 1;}}

extern "C" int32_t LT_FGrantBegin(LT_FGrant *s,uint64_t generation,uint64_t transfer,uint32_t offer,uint32_t file_id,uint64_t now){if(!s||!generation||!transfer||!offer||offer>INT32_MAX||s->phase)return 1;s->generation=generation;s->transfer=transfer;s->offer=offer;s->file_id=file_id;s->created=now;s->phase=1;return 0;}
extern "C" int32_t LT_FGrantAuthorize(LT_FGrant *s,const LT_FRequest *r,uint64_t generation,uint64_t transfer,uint64_t now){if(!s||!r||s->phase!=1||s->generation!=generation||s->transfer!=transfer||now<s->created||now-s->created>=120000||r->offer!=s->offer||r->file_id!=s->file_id||!r->packet||r->packet>INT32_MAX||r->packet<=s->last_replay||(r->mode!=0x60&&r->mode!=0x62))return 1;s->last_replay=r->packet;s->phase=2;return 0;}
extern "C" void LT_FGrantEnd(LT_FGrant *s){if(s){const auto replay=s->last_replay;*s={};s->last_replay=replay;}}
