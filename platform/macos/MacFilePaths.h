#pragma once
#include <cerrno>
#include <fcntl.h>
#include <string>
#include <unistd.h>
namespace lt_file_paths {
// Shared descriptor-relative parent walk used by ordinary and directory saves.
inline int openDirectory(const std::string &path) {
 if(path.empty()||path[0]!='/'||path.find('\0')!=std::string::npos){errno=EINVAL;return -1;}
 int fd=::open("/",O_RDONLY|O_DIRECTORY|O_CLOEXEC);if(fd<0)return -1;
 size_t begin=1;
 while(begin<path.size()){
  auto end=path.find('/',begin);if(end==std::string::npos)end=path.size();auto item=path.substr(begin,end-begin);
  if(item.empty()||item=="."||item==".."){close(fd);errno=EINVAL;return -1;}
  int next=openat(fd,item.c_str(),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
  if(next<0){int error=errno;close(fd);errno=error;return -1;}close(fd);fd=next;begin=end+1;
 }return fd;
}
inline bool split(const std::string &path,std::string &parent,std::string &name){
 auto at=path.rfind('/');if(at==std::string::npos||at+1==path.size()||path.find('\0')!=std::string::npos)return false;
 name=path.substr(at+1);if(name=="."||name==".."||name.size()>255)return false;parent=at?path.substr(0,at):"/";return true;
}
}
