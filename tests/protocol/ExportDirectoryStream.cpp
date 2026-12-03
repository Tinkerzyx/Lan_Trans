// TEST ONLY. Real SendDirFile traversal and DecodeDirEntry; no product startup.
#include "../../upstream/ipmsg-master/src/ipmsg.h"
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <string>
#include <thread>
#include <vector>
#include <stdexcept>
#ifndef LANTRANS_DIRECTORY_HEADER_TEST
#error Missing directory header test seam
#endif
int LT_DirectoryHeaderSlice=0;
namespace fs=std::filesystem;
using Bytes=std::vector<BYTE>;
static void require(bool ok,const char *why){if(!ok)throw std::runtime_error(why);}
class ReferenceApp final:public TApp {
public:ReferenceApp():TApp(GetModuleHandleW(nullptr),const_cast<char*>(""),SW_HIDE){}
 void InitWindow() override {throw std::runtime_error("No reference windows");}
};
class Sender final:public TMainWin {
public:Sender():TMainWin(nullptr){}
 using TMainWin::SendDirFile;
};
class Decoder final:public TRecvDlg {
public:Decoder():TRecvDlg(nullptr,nullptr,nullptr,nullptr){autoSavedSize=0;msg.command=IPMSG_UTF8OPT;}
 using TRecvDlg::DecodeDirEntry;
};
static std::string hex(const BYTE *bytes,size_t n){std::string s;for(size_t i=0;i<n;++i){s+="0123456789abcdef"[bytes[i]>>4];s+="0123456789abcdef"[bytes[i]&15];}return s;}
static std::string sha256(const BYTE *bytes,size_t n){HCRYPTPROV provider=0;HCRYPTHASH hash=0;
 require(CryptAcquireContextW(&provider,nullptr,nullptr,PROV_RSA_AES,CRYPT_VERIFYCONTEXT)!=0,"Acquire SHA256 provider");
 bool ok=CryptCreateHash(provider,CALG_SHA_256,0,0,&hash)&&CryptHashData(hash,bytes,DWORD(n),0);BYTE digest[32];DWORD length=32;
 ok=ok&&CryptGetHashParam(hash,HP_HASHVAL,digest,&length,0)&&length==32;
 if(hash)CryptDestroyHash(hash);CryptReleaseContext(provider,0);require(ok,"Hash stream bytes");return hex(digest,32);
}
static std::map<std::string,Bytes> load(const char *path){std::ifstream in(path);require(bool(in),"Open stream fixture");std::map<std::string,Bytes> fields;std::string line;
 while(std::getline(in,line)){if(line.empty()||line[0]=='#')continue;if(line.back()=='\r')line.pop_back();auto p=line.find(' ');require(p!=std::string::npos&&(line.size()-p-1)%2==0,"Fixture line");Bytes b;
  for(size_t i=p+1;i<line.size();i+=2){auto v=[](char c){require((c>='0'&&c<='9')||(c>='a'&&c<='f'),"Fixture hex");return c<='9'?c-'0':c-'a'+10;};b.push_back(BYTE(v(line[i])*16+v(line[i+1])));}require(fields.emplace(line.substr(0,p),std::move(b)).second,"Duplicate fixture key");}return fields;
}
static void emit(std::ostream &out,const char *key,const Bytes &b){out<<key<<' '<<hex(b.data(),b.size())<<'\n';}
static std::string decode(const Bytes &wire){Decoder decoder;std::vector<std::string> stack;std::map<std::string,std::string> entries;size_t at=0;bool closed=false;
 while(at<wire.size()){require(!closed&&wire.size()-at>=5,"Trailing or truncated tree");std::string prefix((char*)wire.data()+at,4);char *end=nullptr;auto n=strtoul(prefix.c_str(),&end,16);
  require(end==prefix.c_str()+4&&n>=8&&n<=8192&&n<=wire.size()-at&&wire[at+4]==':',"Header boundary");Bytes b(wire.begin()+at,wire.begin()+at+n);b.push_back(0);FileInfo info;char name[MAX_PATH_U8]={};
  require(decoder.DecodeDirEntry((char*)b.data(),&info,name),"Original DecodeDirEntry failed");at+=n;const auto type=info.Attr()&255;
  require(!strchr(name,'/')&&!strchr(name,'\\')&&strcmp(name,"..")&&strlen(name)>0,"Decoded path component");
  if(type==IPMSG_FILE_RETPARENT){require(!stack.empty()&&!strcmp(name,".")&&info.Size()==0,"Return marker");stack.pop_back();closed=stack.empty();continue;}
  require(strcmp(name,".")&&(type==IPMSG_FILE_DIR||type==IPMSG_FILE_REGULAR),"Entry type/name");std::string path;for(auto &p:stack){path+=p;path+='/';}path+=name;
  if(type==IPMSG_FILE_DIR){require(info.Size()==0&&stack.size()<32,"Directory metadata");require(entries.emplace(path,"D\t"+path+"\n").second,"Duplicate directory");stack.push_back(name);}
  else {require(!stack.empty()&&info.Size()>=0&&uint64(info.Size())<=wire.size()-at,"File body boundary");auto size=size_t(info.Size());std::string row="F\t"+path+"\t"+std::to_string(size)+"\t"+sha256(wire.data()+at,size)+"\n";
   require(entries.emplace(path,row).second,"Duplicate file");at+=size;}
 }
 require(closed&&stack.empty()&&!decoder.hWnd,"Missing root return or unexpected window");std::string manifest;for(auto &e:entries)manifest+=e.second;return manifest;
}
struct Sockets {
 SOCKET listener=INVALID_SOCKET,sender=INVALID_SOCKET,receiver=INVALID_SOCKET;std::thread reader;Bytes bytes;std::string error;
 Sockets(){WSADATA data{};require(WSAStartup(MAKEWORD(2,2),&data)==0,"WSAStartup");}
 ~Sockets(){if(listener!=INVALID_SOCKET)closesocket(listener);if(sender!=INVALID_SOCKET)closesocket(sender);if(receiver!=INVALID_SOCKET)closesocket(receiver);if(reader.joinable())reader.join();WSACleanup();}
 void start(){listener=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);require(listener!=INVALID_SOCKET,"Loopback listener");sockaddr_in a{};a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
  require(bind(listener,(sockaddr*)&a,sizeof(a))==0&&listen(listener,1)==0,"Bind loopback port0");int n=sizeof(a);require(getsockname(listener,(sockaddr*)&a,&n)==0,"Get loopback port");sender=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);require(sender!=INVALID_SOCKET&&connect(sender,(sockaddr*)&a,sizeof(a))==0,"Connect local capture");receiver=accept(listener,nullptr,nullptr);require(receiver!=INVALID_SOCKET,"Accept local capture");closesocket(listener);listener=INVALID_SOCKET;
  DWORD timeout=5000;require(!setsockopt(sender,SOL_SOCKET,SO_SNDTIMEO,(char*)&timeout,sizeof(timeout))&&!setsockopt(receiver,SOL_SOCKET,SO_RCVTIMEO,(char*)&timeout,sizeof(timeout)),"Set capture bounds");
  reader=std::thread([this]{BYTE b[8192];for(;;){int n=recv(receiver,(char*)b,sizeof(b),0);if(n==0)return;if(n<0){error="Capture receive failed";return;}if(bytes.size()+n>2*1024*1024){error="Capture limit";return;}bytes.insert(bytes.end(),b,b+n);}});
 }
 void finish(){require(shutdown(sender,SD_SEND)==0,"Finish actual stream");reader.join();require(error.empty(),error.c_str());}
};
static void write(const fs::path &p,const Bytes &b){std::ofstream out(p,std::ios::binary);out.write((char*)b.data(),b.size());require(bool(out),"Write temporary test source");}
static void fixedTime(const fs::path &p){HANDLE h=CreateFileW(p.c_str(),FILE_WRITE_ATTRIBUTES,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS,nullptr);require(h!=INVALID_HANDLE_VALUE,"Open test metadata");FILETIME t{};UnixTime2FileTime(1700000000,&t);BOOL ok=SetFileTime(h,&t,&t,&t);CloseHandle(h);require(ok!=FALSE,"Fix source times");}
static Bytes generate(const char *scratch,bool encrypted=false){fs::path base=fs::u8path(scratch);require(fs::is_directory(base)&&fs::is_empty(base),"Scratch must be new and empty");fs::path root=base/fs::u8path(u8"目录 资料 👋");require(fs::create_directory(root),"Create owned root");
 struct Cleanup{fs::path root;~Cleanup(){std::error_code e;fs::remove_all(root,e);}} cleanup{root};
 auto nested=root/fs::u8path(u8"嵌套");fs::create_directories(nested/"empty");std::string payload="directory fixture";write(nested/fs::u8path(u8"中文 文件.bin"),Bytes(payload.begin(),payload.end()));write(root/"zero.bin",{});write(root/fs::u8path(u8"表情 👋.txt"),Bytes{'e','m','o','j','i'});
 Bytes chunks(65553);for(size_t i=0;i<chunks.size();++i)chunks[i]=BYTE(i*37+11);write(nested/"chunks.bin",chunks);
 for(auto &e:fs::recursive_directory_iterator(root))fixedTime(e.path());fixedTime(root);
 Sender sender;require(!sender.hWnd,"No product window");Sockets sockets;sockets.start();FileInfo info;auto path=root.u8string();info.SetFname(path.c_str());info.SetAttr(IPMSG_FILE_DIR);ConnectInfo connection{};connection.sd=sockets.sender;
 SendFileObj obj;obj.conInfo=&connection;obj.fileInfo=&info;obj.command=IPMSG_GETDIRFILES|IPMSG_UTF8OPT;obj.isDir=TRUE;obj.status=FS_DIRFILESTART;obj.dirCnt=0;obj.offset=0;obj.payloadBytes=0;obj.hFile=INVALID_HANDLE_VALUE;
 std::vector<HANDLE> handles(MAX_PATH_U8/2,INVALID_HANDLE_VALUE);obj.hDir=handles.data();require(obj.vbuf.AllocBuf(4096)!=FALSE,"Allocate actual sender buffer");require(GetFileInfomationU8(path.c_str(),&obj.fdata)!=FALSE,"Read actual root metadata"); obj.fdata.nFileSizeHigh=7;obj.fdata.nFileSizeLow=81920; // Deliberately nonzero physical directory metadata.
 BYTE testKey[32]={1,2,3,4},testNonce[16]={9,8,7};
 if(encrypted)obj.aes.Init(testKey,sizeof(testKey),testNonce);
 struct FileCleanup{SendFileObj &obj;~FileCleanup(){if(obj.hFile!=INVALID_HANDLE_VALUE)CloseHandle(obj.hFile);for(int i=0;i<obj.dirCnt;++i)if(obj.hDir[i]!=INVALID_HANDLE_VALUE)FindClose(obj.hDir[i]);}} fileCleanup{obj};
 const ULONGLONG deadline=GetTickCount64()+10000;size_t calls=0;
 while(obj.status!=FS_COMPLETE){require(++calls<100000&&GetTickCount64()<deadline,"Actual traversal bound");require(sender.SendDirFile(&obj)!=FALSE,"Actual SendDirFile failed");}
 require(obj.payloadBytes==65575,"Actual sender body accounting");sockets.finish();if(encrypted){AES decoder;decoder.Init(testKey,sizeof(testKey),testNonce);decoder.EncryptCTR(sockets.bytes.data(),sockets.bytes.data(),sockets.bytes.size());}std::cout<<"PASS actual SendDirFile/OpenSendFile/SendFile/MakeDirHeader: "<<calls<<" calls, "<<sockets.bytes.size()<<" stream bytes, 65575 body bytes; loopback plaintext before CTR\n";return sockets.bytes;
}
int main(int argc,char **argv){try{ReferenceApp app;require(argc>=3,"Usage: generate scratch output | verify fixture");if(std::string(argv[1])=="generate"){require(argc==4,"Generate arguments");auto wire=generate(argv[2]);auto manifest=decode(wire);
 for(int slice:{1,3,7}){
  LT_DirectoryHeaderSlice=slice;
  for(bool encrypted:{false,true}){
   auto split=generate(argv[2],encrypted);
   require(split==wire,"Fragmented/CTR tree differs from full-write bytes");
   require(decode(split)==manifest,"Fragmented directory manifest mismatch");
  }
 }
 LT_DirectoryHeaderSlice=0;
 std::cout<<"PASS forced 1/3/7 byte header writes (entry/file/return), nonzero directory metadata normalized to zero, exact plaintext/CTR tree bytes and bodies\n";
 std::ofstream out(argv[3],std::ios::binary);require(bool(out),"Open capture output");out<<"# Actual Windows SendDirFile tree via loopback capture; TEST temporary source, plaintext before CTR, NOT header composition\n";emit(out,"tree.stream",wire);emit(out,"tree.manifest",Bytes(manifest.begin(),manifest.end()));out.flush();require(bool(out),"Write capture fixture");std::cout<<manifest;}
 else {require(std::string(argv[1])=="verify"&&argc==3,"Verify arguments");auto f=load(argv[2]);auto manifest=decode(f.at("tree.stream"));if(f.count("tree.manifest"))require(Bytes(manifest.begin(),manifest.end())==f.at("tree.manifest"),"Stored original decoder tree manifest differs");std::cout<<manifest;std::cout<<"PASS actual Windows DecodeDirEntry tree/header/body/root-return inspection: "<<sha256(f.at("tree.stream").data(),f.at("tree.stream").size())<<"\n";}
 return 0;}catch(const std::exception &e){std::cerr<<"FAIL directory stream: "<<e.what()<<'\n';return 1;}}
