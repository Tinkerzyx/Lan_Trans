#pragma once
#include "CoreDirectoryStream.h"
#include "../MacFilePaths.h"
#include <dirent.h>
#include <sys/stat.h>
#include <cstdio>
#include <cstdlib>
namespace lt_directory {
// One owner. Destination is a new user-selected path, not a peer-provided path.
// This is a plaintext disk sink; transport/context authorization stays outside.
class Sink {
 Stream stream_;
 int parent_=-1,root_=-1,file_=-1;
 std::vector<int> stack_;
 std::string target_,temporary_;
 bool failed_=false,committed_=false;
 int error_=0;uint64_t total_=0,completed_=0;
 static void closeFD(int &fd){if(fd>=0){close(fd);fd=-1;}}
 static void removeContents(int fd){
  int copy=dup(fd);if(copy<0)return;DIR *dir=fdopendir(copy);if(!dir){close(copy);return;}
  while(auto *entry=readdir(dir)){
   if(!strcmp(entry->d_name,".")||!strcmp(entry->d_name,".."))continue;
   struct stat st{};if(fstatat(fd,entry->d_name,&st,AT_SYMLINK_NOFOLLOW))continue;
   if(S_ISDIR(st.st_mode)){int child=openat(fd,entry->d_name,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);if(child>=0){removeContents(child);close(child);}unlinkat(fd,entry->d_name,AT_REMOVEDIR);}
   else unlinkat(fd,entry->d_name,0);
  }closedir(dir);
 }
 bool sameRoot()const{
  struct stat a{},b{};return root_>=0&&!fstat(root_,&a)&&!fstatat(parent_,temporary_.c_str(),&b,AT_SYMLINK_NOFOLLOW)&&S_ISDIR(b.st_mode)&&a.st_dev==b.st_dev&&a.st_ino==b.st_ino;
 }
 void cleanup(){
  closeFD(file_);for(auto &fd:stack_)closeFD(fd);stack_.clear();
  if(!committed_&&!temporary_.empty()){
   if(root_>=0){bool named=sameRoot();removeContents(root_);if(named)unlinkat(parent_,temporary_.c_str(),AT_REMOVEDIR);}
   else if(parent_>=0)unlinkat(parent_,temporary_.c_str(),AT_REMOVEDIR);
  }
  closeFD(root_);closeFD(parent_);temporary_.clear();
 }
 bool fail(int error=4){error_=error;failed_=true;stream_.cancel();cleanup();return false;}
 bool closeFile(){if(file_<0)return true;bool good=fsync(file_)==0;closeFD(file_);return good;}
 bool apply(const Stream::Event &e){
  total_=e.announced;completed_=e.completed;
  std::string name((char*)e.header.name,e.header.name_length);
  switch(e.kind){
  case Stream::None:return true;
  case Stream::Enter:{
   if(e.depth==1){int fd=dup(root_);if(fd<0)return false;stack_.push_back(fd);return true;}
   if(stack_.empty()||mkdirat(stack_.back(),name.c_str(),0700))return false;
   int fd=openat(stack_.back(),name.c_str(),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);if(fd<0)return false;stack_.push_back(fd);return true;
  }
  case Stream::File:
   if(stack_.empty()||file_>=0)return false;
   file_=openat(stack_.back(),name.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600);
   return file_>=0&&(e.header.size!=0||closeFile());
  case Stream::Body:{
   if(file_<0||!e.body||!e.bodyLength)return false;size_t at=0;
   while(at<e.bodyLength){ssize_t n=write(file_,e.body+at,e.bodyLength-at);if(n<0&&errno==EINTR)continue;if(n<=0)return false;at+=size_t(n);}
   return e.remaining!=0||closeFile();
  }
  case Stream::Leave:
   if(stack_.empty()||file_>=0)return false;
   if(fsync(stack_.back()))return false;closeFD(stack_.back());stack_.pop_back();return true;
  }return false;
 }
public:
 Sink(const std::string &destination,std::string rootName):stream_(std::move(rootName)){
  try {
   stack_.reserve(Stream::MaxDepth);std::string parent;
   if(!lt_file_paths::split(destination,parent,target_))throw std::runtime_error("directory target");
   parent_=lt_file_paths::openDirectory(parent);if(parent_<0)throw std::runtime_error("directory parent");
   struct stat existing{};if(!fstatat(parent_,target_.c_str(),&existing,AT_SYMLINK_NOFOLLOW)||errno!=ENOENT)throw std::runtime_error("directory target exists");
   for(unsigned attempt=0;attempt<16;attempt++){
    uint8_t random[16];arc4random_buf(random,sizeof(random));std::string name=".LanTrans-dir-";
    for(auto c:random){name+="0123456789abcdef"[c>>4];name+="0123456789abcdef"[c&15];}name+=".part";
    if(!mkdirat(parent_,name.c_str(),0700)){temporary_=name;break;}if(errno!=EEXIST)break;
   }
   if(temporary_.empty())throw std::runtime_error("directory staging");
   root_=openat(parent_,temporary_.c_str(),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);if(root_<0)throw std::runtime_error("directory staging open");
  }catch(...){cleanup();throw;}
 }
 ~Sink(){cleanup();}
 Sink(const Sink&)=delete;Sink& operator=(const Sink&)=delete;
 bool feed(const uint8_t *bytes,uint32_t length){
  if(failed_||committed_)return false;
  if((!bytes&&length)||length>Stream::MaxFeed)return fail(13);
  try {uint32_t at=0;while(at<length){Stream::Event e;if(stream_.feed(bytes+at,length-at,e)||!e.consumed)return fail(stream_.error()?stream_.error():13);if(!apply(e))return fail();at+=e.consumed;}return true;}catch(...){return fail();}
 }
 bool finish(uint64_t expected=0){
  if(committed_)return true;if(failed_)return false;
  if(stream_.finish())return fail(stream_.error());
  if(expected&&completed_!=expected)return fail(19);
  if(file_>=0||!stack_.empty()||!sameRoot()||fsync(root_))return fail();
  if(renameatx_np(parent_,temporary_.c_str(),parent_,target_.c_str(),RENAME_EXCL))return fail();
  committed_=true;temporary_.clear();(void)fsync(parent_);cleanup();return true;
 }
 void cancel(){if(!committed_)fail();}
 int error()const{return error_;}
 uint64_t total()const{return total_;}
 uint64_t completed()const{return completed_;}
 bool rootClosed()const{return stream_.state()==Stream::RootClosed;}
 bool committed()const{return committed_;}
};
}
