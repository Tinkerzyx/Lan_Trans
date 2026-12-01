#import <Cocoa/Cocoa.h>
#import "MessageCenter.h"
#import "RecvFile.h"
#include <sys/socket.h>
#include <unistd.h>
#include <cassert>
#include <string>
#include <set>
#include <vector>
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
 assert(at==wire.size()&&!depth&&dirs==2&&parents==2&&files==2&&names.size()==2);
 // Capture source compatibility constraints, not permissive native readiness.
 RecvAttachment *escaped=[center parseAttachmentBuffer:@"a::b.bin:100000001:1:14=6553f100:" needReadModTime:NO];
 assert(escaped&&escaped.type==ATTACH_TYPE_REGULAR_FILE&&escaped.size==UINT64_C(0x100000001)&&[escaped.name isEqual:@"a_b.bin"]);
 RecvAttachment *parent=[center parseAttachmentBuffer:@".:0:3:" needReadModTime:NO];assert(parent.type==ATTACH_TYPE_RET_PARENT);
 // Windows source MakeDirHeader emits high/low size with zero padding.
 RecvAttachment *windowsShape=[center parseAttachmentBuffer:@"large.bin:100000001:1:14=6553f100:16=6553f100:" needReadModTime:NO];
 assert(windowsShape.size==UINT64_C(0x100000001)); // constructed shape, not Windows runtime export.
 assert([fm removeItemAtPath:base error:nil]);
 puts("PASS original Mac sendDirectory + parser: actual IPC tree headers/bodies, UTF8, empty folder/file, nested return markers, 64-bit and colon mapping; no receive writes/crypto/production listeners");
}}
