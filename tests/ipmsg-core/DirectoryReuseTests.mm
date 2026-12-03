#import <Cocoa/Cocoa.h>
#import "MessageCenter.h"
#import "RecvFile.h"
#include <sys/socket.h>
#include <unistd.h>
#include <cassert>
#include <string>
#include <set>
#include <vector>
#include <fstream>
#include <map>
#include "LanTransIPCore.h"
#include "CoreDirectoryStream.h"
// Existing upstream implementation; no product networking or download entry.
@interface MessageCenter (DirectoryReuseProbe)
- (BOOL)sendDirectory:(NSString *)path attrs:(NSDictionary *)attrs to:(int)sock useUTF8:(BOOL)utf8;
- (RecvAttachment *)parseAttachmentBuffer:(NSString *)buf needReadModTime:(BOOL)flag;
@end
int main(){@autoreleasepool {
 char temp[]="/tmp/lantrans-directory-reuse.XXXXXX";assert(mkdtemp(temp));
 NSFileManager *fm=NSFileManager.defaultManager;
 NSString *base=[NSString stringWithUTF8String:temp];
 NSString *root=[base stringByAppendingPathComponent:@"目录 资料 👋"];
 assert([fm createDirectoryAtPath:[root stringByAppendingPathComponent:@"空目录"] withIntermediateDirectories:YES attributes:nil error:nil]);
 NSData *payload=[@"directory fixture" dataUsingEncoding:NSUTF8StringEncoding];
 assert([payload writeToFile:[root stringByAppendingPathComponent:@"中文 文件.bin"] atomically:YES]);
 assert([[NSData data]writeToFile:[root stringByAppendingPathComponent:@"zero.bin"] atomically:YES]);
 int pair[2];assert(!socketpair(AF_UNIX,SOCK_STREAM,0,pair));
 MessageCenter *center=[MessageCenter new];
 assert([center sendDirectory:root attrs:nil to:pair[0] useUTF8:YES]);
 assert(!shutdown(pair[0],SHUT_WR));
 std::vector<uint8_t> wire;uint8_t bytes[4096];ssize_t n;
 while((n=read(pair[1],bytes,sizeof(bytes)))>0)wire.insert(wire.end(),bytes,bytes+n);
 assert(n==0);close(pair[0]);close(pair[1]);
 // Consume actual headers and bodies in traversal order, without opening any
 // received paths. Original RecvFile.openHandle is deliberately never called.
 size_t at=0;unsigned depth=0,dirs=0,parents=0,files=0;std::set<std::string> names;
 while(at<wire.size()){
  assert(wire.size()-at>=5&&wire[at+4]==':');std::string prefix((char*)wire.data()+at,4);
  char *end=nullptr;unsigned long length=strtoul(prefix.c_str(),&end,16);
  assert(end==prefix.c_str()+4&&length>=8&&length<=8192&&length<=wire.size()-at);
  NSString *body=[[NSString alloc]initWithBytes:wire.data()+at+5 length:length-5 encoding:NSUTF8StringEncoding];assert(body);
  RecvAttachment *entry=[center parseAttachmentBuffer:body needReadModTime:NO];assert([entry isKindOfClass:RecvFile.class]);
  LT_ICDirectoryHeader checked{};assert(!LT_ICDirectoryHeaderRead(wire.data()+at,uint32_t(length),&checked));
  assert(checked.size==entry.size&&std::string((char*)checked.name,checked.name_length)==entry.name.UTF8String);
  at+=length;
  if(entry.type==ATTACH_TYPE_DIRECTORY){assert(entry.size==0);++depth;++dirs;}
  else if(entry.type==ATTACH_TYPE_RET_PARENT){assert(depth&&entry.size==0&&[entry.name isEqual:@"."]);--depth;++parents;}
  else {assert(entry.type==ATTACH_TYPE_REGULAR_FILE&&depth);++files;names.insert(entry.name.UTF8String);assert(entry.size<=wire.size()-at);
   if([entry.name isEqual:@"中文 文件.bin"]){assert(entry.size==payload.length&&!memcmp(wire.data()+at,payload.bytes,payload.length));}
   else assert([entry.name isEqual:@"zero.bin"]&&entry.size==0);
   at+=entry.size;
  }
  if(!depth)assert(at==wire.size());
 }
 for(unsigned width:{1u,2u,3u,4u,5u,7u,16u,257u,65536u}){
  lt_directory::Stream stream("目录 资料 👋");size_t offset=0;unsigned enter=0,leave=0,file=0;std::vector<uint8_t> body;
  while(offset<wire.size()){lt_directory::Stream::Event e;unsigned n=unsigned(std::min<size_t>(width,wire.size()-offset));assert(!stream.feed(wire.data()+offset,n,e)&&e.consumed&&e.consumed<=n);offset+=e.consumed;
   if(e.kind==lt_directory::Stream::Enter)++enter;if(e.kind==lt_directory::Stream::Leave)++leave;if(e.kind==lt_directory::Stream::File)++file;
   if(e.kind==lt_directory::Stream::Body)body.insert(body.end(),e.body,e.body+e.bodyLength);
  }
  assert(stream.state()==lt_directory::Stream::RootClosed&&!stream.finish()&&stream.state()==lt_directory::Stream::Complete&&enter==2&&leave==2&&file==2&&body.size()==payload.length&&!memcmp(body.data(),payload.bytes,payload.length));
 }
 assert(at==wire.size()&&!depth&&dirs==2&&parents==2&&files==2&&names.size()==2);
 // Capture source compatibility constraints, not permissive native readiness.
 RecvAttachment *escaped=[center parseAttachmentBuffer:@"a::b.bin:100000001:1:14=6553f100:" needReadModTime:NO];
 assert(escaped&&escaped.type==ATTACH_TYPE_REGULAR_FILE&&escaped.size==UINT64_C(0x100000001)&&[escaped.name isEqual:@"a_b.bin"]);
 RecvAttachment *parent=[center parseAttachmentBuffer:@".:0:3:" needReadModTime:NO];assert(parent.type==ATTACH_TYPE_RET_PARENT);
 // Windows source MakeDirHeader emits high/low size with zero padding.
 RecvAttachment *windowsShape=[center parseAttachmentBuffer:@"large.bin:100000001:1:14=6553f100:16=6553f100:" needReadModTime:NO];
 assert(windowsShape.size==UINT64_C(0x100000001)); // constructed shape, not Windows runtime export.
 // Pin actual Windows exported headers, not a second formatter.
 std::ifstream fixture("tests/protocol/directory-header-reference.txt");assert(fixture);std::string line;unsigned records=0;
 const std::map<std::string,std::pair<uint64_t,uint32_t>> expected={{"root",{0,2}},{"nested",{0,2}},{"empty-directory",{0,2}},{"regular0",{0,1}},{"regular17",{17,1}},{"retparent",{0,3}},{"retparent-times",{0,3}},{"large64",{UINT64_C(0x100000001),1}}};
 for(;std::getline(fixture,line);){if(line.empty()||line[0]=='#')continue;auto sep=line.find(' ');assert(sep!=std::string::npos);auto key=line.substr(0,sep);if(key=="regular17.body-example")continue;assert(key.size()>7&&key.substr(key.size()-7)==".header");auto item=expected.at(key.substr(0,key.size()-7));std::vector<uint8_t> record;
  for(size_t i=sep+1;i<line.size();i+=2)record.push_back(uint8_t(std::stoul(line.substr(i,2),nullptr,16)));
  LT_ICDirectoryHeader value{};assert(!LT_ICDirectoryHeaderRead(record.data(),uint32_t(record.size()),&value));assert(value.struct_size==288&&value.size==item.first&&value.type==item.second&&value.attribute==item.second);
  assert(value.mtime==(key=="retparent.header"?0:1700000000));++records;
  for(size_t length=0;length<record.size();length++){memset(&value,0x5a,sizeof(value));LT_ICDirectoryHeader zero{};assert(LT_ICDirectoryHeaderRead(record.data(),uint32_t(length),&value)!=0&&!memcmp(&value,&zero,sizeof(value)));}
 }
 assert(records==8);
 auto frame=[](const std::string &body){std::string value="0000:"+body;char prefix[5];snprintf(prefix,sizeof(prefix),"%04x",unsigned(value.size()));value.replace(0,4,prefix);return value;};
 auto rejected=[&](const std::string &record){LT_ICDirectoryHeader out,zero{};memset(&out,0x5a,sizeof(out));assert(LT_ICDirectoryHeaderRead((const uint8_t*)record.data(),uint32_t(record.size()),&out)!=0&&!memcmp(&out,&zero,sizeof(out)));};
 for(auto body:{"../escape:0:1:","a/b:0:1:","a\\b:0:1:",".:0:1:","root:1:2:","bad:0:3:","file:0:4:","file:0x:1:","file:10000000000000000:1:","file:0:100000001:","file:0:1:14=1:14=2:","file:0:1:14=100000000:"})rejected(frame(body));
 auto nul=frame("file:0:1:");nul[5]=0;rejected(nul);auto badUTF8=frame("file:0:1:");badUTF8[5]=char(0xff);rejected(badUTF8);rejected(std::string(8193,'x'));rejected("000b:.:0:3:extra");
 auto escapedHeader=frame("a::b.bin:100000001:1:14=6553f100:");LT_ICDirectoryHeader inspected{};assert(!LT_ICDirectoryHeaderRead((const uint8_t*)escapedHeader.data(),uint32_t(escapedHeader.size()),&inspected)&&std::string((char*)inspected.name,inspected.name_length)=="a_b.bin");
 puts("PASS guarded original directory parser: 8 actual Windows headers, exact UInt64/UTF8/types/times, every truncation clears output, invalid framing/path/type/extension refused; metadata only");
 assert([fm removeItemAtPath:base error:nil]);
 puts("PASS original Mac sendDirectory + parser: actual IPC tree headers/bodies, UTF8, empty folder/file, nested return markers, 64-bit and colon mapping; no receive writes/crypto/production listeners");
}}
