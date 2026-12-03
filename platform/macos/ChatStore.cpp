#include "ChatStore.h"
#include "../../shared/engine/CryptoBackend.h"
#include <CommonCrypto/CommonDigest.h>
#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <pwd.h>
#include <stdexcept>
#include <sys/stat.h>
#include <unistd.h>
namespace lt_chat {
namespace {
struct FD {int fd;explicit FD(int n):fd(n){}~FD(){if(fd>=0)close(fd);}FD(const FD &)=delete;FD &operator=(const FD &)=delete;};
struct Sensitive {std::vector<uint8_t> v;~Sensitive(){if(!v.empty())lt_crypto::wipe(v.data(),static_cast<uint32_t>(v.size()));}};
void require(bool b,const char *code="storage_unsafe"){if(!b)throw StoreError(code);}
void validate(int fd,bool dir,bool exact){struct stat st={};require(fd>=0&&!fstat(fd,&st)&&st.st_uid==getuid());require(dir?S_ISDIR(st.st_mode):S_ISREG(st.st_mode));if(exact)require((st.st_mode&07777)==(dir?0700:0600));if(!dir)require(st.st_nlink==1&&st.st_size>0&&st.st_size<=4096);}
int openDirectoryPath(const std::string &path,bool &created){
 require(!path.empty()&&path[0]=='/');FD current(open("/",O_RDONLY|O_DIRECTORY));require(current.fd>=0);size_t at=1;
 while(at<path.size()){
  const auto end=path.find('/',at);const auto name=path.substr(at,end==std::string::npos?path.size()-at:end-at);require(!name.empty()&&name!="."&&name!="..");const bool final=end==std::string::npos;
  int next=openat(current.fd,name.c_str(),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
  if(next<0&&errno==ENOENT){require(!mkdirat(current.fd,name.c_str(),0700));require(!fsync(current.fd));if(final)created=true;next=openat(current.fd,name.c_str(),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);}
  require(next>=0);if(final){FD result(next);validate(next,true,true);result.fd=-1;return next;}close(current.fd);current.fd=next;at=end+1;
 }throw StoreError("storage_path_invalid");
}
bool read(int directory,const std::string &name,Sensitive &out){
 FD fd(openat(directory,name.c_str(),O_RDONLY|O_NOFOLLOW|O_CLOEXEC|O_NONBLOCK));if(fd.fd<0&&errno==ENOENT)return false;validate(fd.fd,false,true);struct stat st={};require(!fstat(fd.fd,&st));out.v.resize(static_cast<size_t>(st.st_size));size_t used=0;
 while(used<out.v.size()){auto n=::read(fd.fd,out.v.data()+used,out.v.size()-used);if(n<0&&errno==EINTR)continue;require(n>0,"storage_io_failed");used+=static_cast<size_t>(n);}uint8_t extra=0;require(::read(fd.fd,&extra,1)==0);return true;
}
void save(int directory,const std::string &name,const uint8_t *data,size_t length){
 uint8_t random[16];require(lt_crypto::backend::random(random,16),"storage_crypto_failed");std::string tmp=".new-";for(auto b:random){tmp+="0123456789abcdef"[b>>4];tmp+="0123456789abcdef"[b&15];}
 FD fd(openat(directory,tmp.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600));require(fd.fd>=0);
 try {require(!fchmod(fd.fd,0600));size_t done=0;while(done<length){auto n=write(fd.fd,data+done,length-done);if(n<0&&errno==EINTR)continue;require(n>0,"storage_io_failed");done+=static_cast<size_t>(n);}require(!fsync(fd.fd),"storage_io_failed");require(!linkat(directory,tmp.c_str(),directory,name.c_str(),0),"storage_io_failed");require(!unlinkat(directory,tmp.c_str(),0),"storage_io_failed");require(!fsync(directory),"storage_io_failed");}
 catch(...){unlinkat(directory,tmp.c_str(),0);throw;}
}
std::string filename(const std::string &token){require(token.size()==68&&token.substr(0,4)=="LT3-");for(size_t i=4;i<68;++i)require((token[i]>='0'&&token[i]<='9')||(token[i]>='a'&&token[i]<='f'));return token.substr(4)+".der";}
}
std::vector<uint8_t> exportPublic(const LT_CKey *key){uint32_t n=0;require(!LT_MacCryptoKeyExport(key,0,nullptr,0,&n),"storage_crypto_failed");std::vector<uint8_t> out(n);require(!LT_MacCryptoKeyExport(key,0,out.data(),n,&n),"storage_crypto_failed");return out;}
std::string fingerprint(const std::vector<uint8_t> &der){uint8_t digest[32];require(CC_SHA256(der.data(),static_cast<CC_LONG>(der.size()),digest),"storage_crypto_failed");std::string result;for(auto b:digest){result+="0123456789abcdef"[b>>4];result+="0123456789abcdef"[b&15];}return result;}
namespace {
uint32_t publicHex(const std::string &s){
 require(!s.empty()&&s.size()<=8,"public_invalid");uint32_t n=0;
 for(char c:s){if(c>='A'&&c<='F')c=static_cast<char>(c-'A'+'a');
  const auto at=std::string("0123456789abcdef").find(c);require(at<16,"public_invalid");n=(n<<4)|static_cast<uint32_t>(at);
 }return n;
}
}
bool publicRequestSupported(const uint8_t *p,uint32_t n){
 if(!p||!n||n>8)return false;
 try{return (publicHex(std::string(reinterpret_cast<const char *>(p),n))&0x40100004)==0x40100004;}catch(...){return false;}
}
Key parsePublicAnswer(const uint8_t *p,uint32_t n){return parsePublicAnswer(p,n,nullptr);}
Key parsePublicAnswer(const uint8_t *p,uint32_t n,uint32_t *capabilities){
 if(capabilities)*capabilities=0;
 require(p&&n&&n<=1024,"public_invalid");const std::string body(reinterpret_cast<const char *>(p),n);
 const auto colon=body.find(':'),dash=body.find('-');require(colon!=std::string::npos&&dash!=std::string::npos&&dash>colon,"public_invalid");
 const uint32_t declared=publicHex(body.substr(0,colon));
 require((declared&0x40100004)==0x40100004,"public_capability_unsupported");
 require(publicHex(body.substr(colon+1,dash-colon-1))==65537,"public_invalid");
 const auto text=body.substr(dash+1);require(text.size()==512,"public_invalid");
 std::vector<uint8_t> der={0x30,0x82,1,0x0a,2,0x82,1,1,0};
 for(size_t i=0;i<text.size();i+=2)der.push_back(static_cast<uint8_t>(publicHex(text.substr(i,2))));
 der.insert(der.end(),{2,3,1,0,1});LT_CKey *key=nullptr;
 require(!LT_MacCryptoKeyImport(der.data(),static_cast<uint32_t>(der.size()),0,&key),"public_invalid");if(capabilities)*capabilities=declared;return Key(key,LT_MacCryptoKeyFree);
}
std::string publicAnswer(const LT_CKey *key,uint32_t capabilities){
 require(capabilities==0x40500004||capabilities==0x41d00004,"public_capability_unsupported");uint8_t modulus[256];require(lt_crypto::backend::keyInfo(key,modulus),"storage_public_export_failed");
 std::string out=capabilities==0x40500004?"40500004:10001-":"41d00004:10001-";for(auto b:modulus){out+="0123456789abcdef"[b>>4];out+="0123456789abcdef"[b&15];}return out;
}
Store::Store(const std::string &path){
 try {
  bool created=false;directory=openDirectoryPath(path,created);Sensitive der;const bool exists=read(directory,"private.der",der);
  require(exists||created,"storage_private_missing");LT_CKey *key=nullptr;
  if(exists){require(!LT_MacCryptoKeyImport(der.v.data(),static_cast<uint32_t>(der.v.size()),1,&key),"storage_private_invalid");ownKey.reset(key);}
  else {require(!LT_MacCryptoKeyGenerate(&key),"storage_crypto_failed");ownKey.reset(key);uint32_t n=0;require(!LT_MacCryptoKeyExport(key,1,nullptr,0,&n),"storage_crypto_failed");der.v.resize(n);require(!LT_MacCryptoKeyExport(key,1,der.v.data(),n,&n),"storage_crypto_failed");save(directory,"private.der",der.v.data(),der.v.size());}
  if(!mkdirat(directory,"trust",0700))require(!fsync(directory),"storage_io_failed");else if(errno!=EEXIST)require(false);trustDirectory=openat(directory,"trust",O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);validate(trustDirectory,true,true);
 }catch(...){if(trustDirectory>=0)close(trustDirectory);if(directory>=0)close(directory);trustDirectory=directory=-1;throw;}
}
Store::~Store(){if(trustDirectory>=0)close(trustDirectory);if(directory>=0)close(directory);}
int Store::check(const std::string &token,const std::vector<uint8_t> &der){
 const auto name=filename(token);Sensitive existing,marker;const bool hasKey=read(trustDirectory,name,existing),hasMarker=read(directory,"peer-"+name+".pin",marker);require(hasKey==hasMarker,"storage_pin_incomplete");if(!hasKey)return 0;
 LT_CKey *p=nullptr;require(!LT_MacCryptoKeyImport(existing.v.data(),static_cast<uint32_t>(existing.v.size()),0,&p),"storage_public_invalid");Key key(p,LT_MacCryptoKeyFree);
 const auto digest=fingerprint(existing.v);require(marker.v.size()==digest.size()&&!std::memcmp(marker.v.data(),digest.data(),digest.size()),"storage_pin_invalid");require(existing.v==der,"pinned_key_conflict");return 1;
}
void Store::accept(const std::string &token,const std::vector<uint8_t> &der){
 LT_CKey *p=nullptr;require(!LT_MacCryptoKeyImport(der.data(),static_cast<uint32_t>(der.size()),0,&p));Key key(p,LT_MacCryptoKeyFree);if(check(token,der))return;
 // Marker first: an interrupted multi-file creation fails closed next time.
 const auto name=filename(token),digest=fingerprint(der);save(directory,"peer-"+name+".pin",reinterpret_cast<const uint8_t *>(digest.data()),digest.size());save(trustDirectory,name,der.data(),der.size());
}
std::string productionStorePath(){const passwd *p=getpwuid(getuid());require(p&&p->pw_dir);return std::string(p->pw_dir)+"/Library/Application Support/LanTransDev";}
}
