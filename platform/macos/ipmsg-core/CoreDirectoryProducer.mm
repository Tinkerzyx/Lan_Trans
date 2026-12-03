#import <Cocoa/Cocoa.h>
#import "MessageCenter.h"
#include "CoreDirectoryWriter.h"
#include "CoreDirectoryProducer.h"
#include "CoreDirectoryStream.h"
#include "../MacFilePaths.h"
#include <sys/socket.h>
#include <sys/stat.h>
#include <dirent.h>
#include <condition_variable>
#include <mutex>
#include <thread>
#include <deque>
#include <atomic>
#include <algorithm>
#include <stdexcept>
namespace lt_directory {
struct ProducerImpl {
 std::string path;int root=-1,current=-1;struct stat currentStat{};
 struct Dir {int fd;struct stat stat;NSArray<NSString *> *children=nil;uint64_t memory=0;};std::vector<Dir> dirs;
 std::mutex mutex;std::condition_variable changed;std::deque<std::vector<uint8_t>> queue;size_t queued=0;
 uint64_t entries=0,nameMemory=0; // Counts are diagnostics, memory is bounded separately.
#ifdef LANTRANS_IPCORE_TESTING
 ProducerTestHooks *testHooks=nullptr;
#endif
 std::atomic<bool> stopped{false};bool finished=false,failed=false;int failureCode=6;std::thread worker;
 ProducerImpl(std::string p,int fd):path(std::move(p)),root(dup(fd)){if(root<0)throw std::runtime_error("directory source");}
 ~ProducerImpl(){stopped=true;changed.notify_all();if(worker.joinable())worker.join();if(current>=0)close(current);for(auto &d:dirs)close(d.fd);if(root>=0)close(root);}
 bool emit(const void *bytes,size_t n){if(!bytes||!n||n>32768)return false;std::unique_lock<std::mutex> lock(mutex);changed.wait(lock,[&]{return stopped||queued+n<=1024*1024;});if(stopped)return false;queue.emplace_back((const uint8_t*)bytes,(const uint8_t*)bytes+n);queued+=n;changed.notify_all();return true;}
 static bool unchanged(const struct stat &a,const struct stat &b){return a.st_dev==b.st_dev&&a.st_ino==b.st_ino&&a.st_size==b.st_size&&a.st_mtimespec.tv_sec==b.st_mtimespec.tv_sec&&a.st_mtimespec.tv_nsec==b.st_mtimespec.tv_nsec&&a.st_ctimespec.tv_sec==b.st_ctimespec.tv_sec&&a.st_ctimespec.tv_nsec==b.st_ctimespec.tv_nsec;}
 int openPath(NSString *name,bool directory,NSDictionary *attrs,struct stat &st){
  std::string p=name.UTF8String;std::string rel;
  if(p==path)rel="";else if(p.size()>path.size()+1&&p.compare(0,path.size()+1,path+"/")==0)rel=p.substr(path.size()+1);else return -1;
  int parent=dup(root);if(parent<0)return -1;
  size_t begin=0;while(begin<rel.size()){
   auto end=rel.find('/',begin);bool last=end==std::string::npos;if(last)end=rel.size();auto item=rel.substr(begin,end-begin);
   if(item.empty()||item=="."||item==".."){close(parent);return -1;}
   int fd=openat(parent,item.c_str(),O_RDONLY|O_NOFOLLOW|O_CLOEXEC|((!last||directory)?O_DIRECTORY:0));close(parent);if(fd<0)return -1;parent=fd;begin=end+1;
  }
  if(fstat(parent,&st)||(directory?!S_ISDIR(st.st_mode):!S_ISREG(st.st_mode))||st.st_ino!=[attrs[NSFileSystemFileNumber]unsignedLongLongValue]||(!directory&&uint64_t(st.st_size)!=[attrs[NSFileSize]unsignedLongLongValue])){close(parent);return -1;}
  return parent;
 }
 bool beginDir(NSString *name,NSDictionary *attrs){if(dirs.size()>=32){failureCode=15;return false;}++entries;struct stat st{};int fd=openPath(name,true,attrs,st);if(fd<0)return false;dirs.push_back({fd,st});return true;}
 // Bound retained name memory across active lists, without an entry count cap.
 // The original traversal consumes this same list and fetches attributes once.
 // A separate open avoids sharing a readdir offset with the pinned descriptor.
 bool collectChildren(){
  int fd=openat(dirs.back().fd,".",O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);if(fd<0)return false;
  DIR *directory=fdopendir(fd);if(!directory){close(fd);return false;}
  NSMutableArray<NSString *> *children=[NSMutableArray new];bool good=true;
  while(!stopped){
   errno=0;struct dirent *entry=readdir(directory);if(!entry){good=errno==0;break;}
   if(!strcmp(entry->d_name,".")||!strcmp(entry->d_name,".."))continue;
#ifdef LANTRANS_IPCORE_TESTING
   if(testHooks){++testHooks->names;while(testHooks->pauseEnumeration&&!stopped)std::this_thread::yield();}
#endif
   if(stopped||nameMemory+strlen(entry->d_name)+128>64*1024*1024){if(!stopped)failureCode=20;good=false;break;}
   nameMemory+=strlen(entry->d_name)+128;dirs.back().memory+=strlen(entry->d_name)+128;NSString *name=[[NSString alloc]initWithBytes:entry->d_name length:strlen(entry->d_name) encoding:NSUTF8StringEncoding];
   if(!name){good=false;break;}[children addObject:name];
  }
  closedir(directory);if(stopped)good=false;if(good)dirs.back().children=children;return good;
 }
 bool beforeReturn(){struct stat now{};return !dirs.empty()&&!fstat(dirs.back().fd,&now)&&unchanged(dirs.back().stat,now);}
 void endDir(){if(!dirs.empty()){nameMemory-=dirs.back().memory;close(dirs.back().fd);dirs.pop_back();}}
 bool prepareFile(NSString *name,NSDictionary *attrs){if(current>=0)return false;++entries;current=openPath(name,false,attrs,currentStat);return current>=0;}
 bool sendFile(){if(current<0)return false;uint64_t left=uint64_t(currentStat.st_size);bool good=true;
  while(left&&!stopped){uint8_t data[32768];ssize_t n=read(current,data,size_t(std::min<uint64_t>(left,sizeof(data))));if(n<0&&errno==EINTR)continue;if(n<=0||!emit(data,size_t(n))){good=false;break;}left-=uint64_t(n);}
  struct stat now{};good=good&&!left&&!stopped&&!fstat(current,&now)&&unchanged(currentStat,now);close(current);current=-1;return good;
 }
};
static thread_local ProducerImpl *writer=nullptr;
}
@interface MessageCenter (DirectoryProducerMethods)
- (BOOL)sendDirectory:(NSString *)path attrs:(NSDictionary *)attrs to:(int)sock useUTF8:(BOOL)utf8;
- (BOOL)sendFileHeader:(NSString *)path attrs:(NSDictionary *)attrs to:(int)sock useUTF8:(BOOL)utf8;
- (BOOL)sendFileData:(NSString *)path to:(int)sock;
@end
@interface LTDirectorySourceCenter : MessageCenter
@property(assign) lt_directory::ProducerImpl *source;
@end
@implementation LTDirectorySourceCenter
- (BOOL)sendDirectory:(NSString *)path attrs:(NSDictionary *)attrs to:(int)sock useUTF8:(BOOL)utf8 {
 if(self.source->stopped)return NO;
 NSFileManager *fm=NSFileManager.defaultManager;if(!attrs)attrs=[fm attributesOfItemAtPath:path error:nil];
 if(!self.source->beginDir(path,attrs))return NO;
 BOOL good=self.source->collectChildren();
 if(good&&!self.source->stopped)good=[super sendDirectory:path attrs:attrs to:sock useUTF8:utf8];
 self.source->endDir();return good;
}
- (BOOL)sendFileHeader:(NSString *)path attrs:(NSDictionary *)attrs to:(int)sock useUTF8:(BOOL)utf8 {
 if(!attrs)attrs=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
 if([attrs[NSFileType]isEqual:NSFileTypeRegular]&&!self.source->prepareFile(path,attrs))return NO;
 return [super sendFileHeader:path attrs:attrs to:sock useUTF8:utf8];
}
- (BOOL)sendFileData:(NSString *)path to:(int)sock {(void)path;(void)sock;return self.source->sendFile();}
@end
extern "C" NSArray *LTIPDirectoryChildren(NSFileManager *fm,NSString *path){
 auto *context=lt_directory::writer;
 if(!context)return [fm contentsOfDirectoryAtPath:path error:NULL];
 return context->stopped||context->dirs.empty()?nil:context->dirs.back().children;
}
extern "C" NSDictionary *LTIPDirectoryAttributes(NSFileManager *fm,NSString *path){
 auto *context=lt_directory::writer;if(context&&context->stopped)return nil;
#ifdef LANTRANS_IPCORE_TESTING
 if(context&&context->testHooks)++context->testHooks->attributes;
#endif
 NSDictionary *attrs=[fm attributesOfItemAtPath:path error:NULL];
 if(context){NSString *type=attrs[NSFileType];if(context->stopped||(![type isEqual:NSFileTypeRegular]&&![type isEqual:NSFileTypeDirectory]))return nil;}
 return attrs;
}
extern "C" ssize_t LTIPDirectoryWrite(int fd,const void *bytes,size_t n,int flags){
 auto *context=lt_directory::writer;if(!context)return send(fd,bytes,n,flags);
 try {if(n==11&&!memcmp(bytes,"000B:.:0:3:",11)&&!context->beforeReturn()){errno=ESTALE;return -1;}if(context->emit(bytes,n))return ssize_t(n);}catch(...){}
 errno=ECANCELED;return -1;
}
namespace lt_directory {
static uint64_t measureFD(int fd,unsigned depth,const std::function<bool()> &stopped){
 if(depth>32)throw std::runtime_error("directory depth");
 struct stat before{},after{};if(fstat(fd,&before))throw std::runtime_error("directory metadata");
 int copy=openat(fd,".",O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);if(copy<0)throw std::runtime_error("directory open");
 DIR *dir=fdopendir(copy);if(!dir){close(copy);throw std::runtime_error("directory enumeration");}
 uint64_t total=0;
 try {for(;;){if(stopped&&stopped())throw std::runtime_error("scan cancelled");errno=0;auto *e=readdir(dir);if(!e){if(errno)throw std::runtime_error("directory enumeration");break;}
  if(!strcmp(e->d_name,".")||!strcmp(e->d_name,".."))continue;
  struct stat st{};if(fstatat(fd,e->d_name,&st,AT_SYMLINK_NOFOLLOW))throw std::runtime_error("source metadata");
  uint64_t size=0;
  if(S_ISDIR(st.st_mode)){int child=openat(fd,e->d_name,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);if(child<0)throw std::runtime_error("source directory");try{size=measureFD(child,depth+1,stopped);}catch(...){close(child);throw;}close(child);}
  else if(S_ISREG(st.st_mode)&&st.st_size>=0)size=uint64_t(st.st_size);
  else throw std::runtime_error("unsupported source");
  if(size>Stream::MaxBytes-total)throw std::runtime_error("source size");total+=size;
 }
 if(fstat(fd,&after)||!ProducerImpl::unchanged(before,after))throw std::runtime_error("source changed");
 }catch(...){closedir(dir);throw;}closedir(dir);return total;
}
uint64_t measureDirectory(int root,const std::function<bool()> &stopped){return measureFD(root,1,stopped);}
std::string wireRootName(const std::string &path){@autoreleasepool {NSString *value=[NSString stringWithUTF8String:path.c_str()];NSString *name=value.lastPathComponent.precomposedStringWithCanonicalMapping;return name?std::string(name.UTF8String):std::string();}}
Producer::Producer(const std::string &path,int root):impl_(std::make_unique<ProducerImpl>(path,root)){start();}
#ifdef LANTRANS_IPCORE_TESTING
Producer::Producer(const std::string &path,int root,ProducerTestHooks *testHooks):impl_(std::make_unique<ProducerImpl>(path,root)){impl_->testHooks=testHooks;start();}
#endif
void Producer::start(){
 auto *context=impl_.get();context->worker=std::thread([context]{bool good=false;
  try {@autoreleasepool {@try {writer=context;LTDirectorySourceCenter *center=[LTDirectorySourceCenter new];center.source=context;good=[center sendDirectory:[NSString stringWithUTF8String:context->path.c_str()] attrs:nil to:-1 useUTF8:YES];} @catch(NSException *error){(void)error;good=false;}}}catch(...){good=false;}
  writer=nullptr;std::lock_guard<std::mutex> lock(context->mutex);context->failed=!good;context->finished=true;context->changed.notify_all();
 });
}
Producer::~Producer()=default;
int Producer::next(std::vector<uint8_t> &out){out.clear();std::lock_guard<std::mutex> lock(impl_->mutex);if(impl_->failed)return impl_->failureCode;if(!impl_->queue.empty()){
 // Formatter writes headers and tiny bodies separately. Drain already queued
 // chunks into one bounded stream block to avoid one worker timer/TCP write
 // per few bytes; never wait for more input or change original wire bytes.
 out.reserve(32768);
 while(!impl_->queue.empty()&&out.size()+impl_->queue.front().size()<=32768){
  auto &chunk=impl_->queue.front();out.insert(out.end(),chunk.begin(),chunk.end());impl_->queued-=chunk.size();impl_->queue.pop_front();
 }
 impl_->changed.notify_all();return 0;
}return impl_->finished?8:4;}
}
