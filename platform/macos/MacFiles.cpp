#include "MacFiles.h"
#include "MacCrypto.h"
#include "../../shared/engine/IPDict.h"
#include "../../shared/engine/WirePacket.h"
#include <CommonCrypto/CommonCryptor.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>
#include <algorithm>
#include <array>
#include <cerrno>
#include <cstring>
#include <sstream>
#include <stdexcept>
#include <thread>
#include <chrono>
namespace lt_files {
namespace {
using Bytes=std::vector<uint8_t>;
struct Error {int code;};
void need(bool b,int c=3){if(!b)throw Error{c};}
void ok(int c){need(c==0);}
std::string hex(uint64_t n){std::ostringstream s;s<<std::hex<<n;return s.str();}
uint32_t randomPacket(){uint32_t p=0;need(lt_crypto::backend::random(reinterpret_cast<uint8_t *>(&p),4));return 1+p%1000000000;}
using Dict=std::unique_ptr<LT_IPContainer,decltype(&LT_IPFree)>;
Dict make(uint32_t type=LT_IP_DICT){LT_IPContainer *p=nullptr;ok(LT_IPCreate(type,&p));return Dict(p,LT_IPFree);}
Dict parse(const uint8_t *p,uint32_t n,uint32_t type=LT_IP_FRAME){LT_IPContainer *d=nullptr;uint32_t used=0;ok(LT_IPParse(p,n,type,&d,&used));Dict result(d,LT_IPFree);need(used==n);return result;}
void put(LT_IPContainer *d,const char *key,const uint8_t *p,uint32_t n){ok(LT_IPPutBytes(d,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),p,n));}
void put(LT_IPContainer *d,const char *key,const std::string &s){put(d,key,reinterpret_cast<const uint8_t *>(s.data()),static_cast<uint32_t>(s.size()));}
void num(LT_IPContainer *d,const char *key,int64_t n){ok(LT_IPPutInt(d,reinterpret_cast<const uint8_t *>(key),static_cast<uint32_t>(std::strlen(key)),n));}
uint32_t index(const LT_IPContainer *d,const char *k){uint32_t i=0;ok(LT_IPFind(d,reinterpret_cast<const uint8_t *>(k),static_cast<uint32_t>(std::strlen(k)),&i));return i;}
LT_IPBytes field(const LT_IPContainer *d,const char *k){LT_IPBytes a={},b={};ok(LT_IPEntry(d,index(d,k),&a,&b));return b;}
uint64_t integer(const LT_IPContainer *d,const char *k){int64_t n=0;ok(LT_IPInt(d,index(d,k),&n));need(n>=0);return static_cast<uint64_t>(n);}
Bytes pack(const LT_IPContainer *d,uint32_t type=LT_IP_FRAME){uint32_t n=0;ok(LT_IPPack(d,type,nullptr,0,&n));Bytes b(n);ok(LT_IPPack(d,type,b.data(),n,&n));return b;}
Bytes seal(const LT_CKey *own,const LT_CKey *peer,const Bytes &b){Bytes out(60000);uint32_t n=0;ok(LT_CSealFile(own,peer,b.data(),static_cast<uint32_t>(b.size()),out.data(),60000,&n));out.resize(n);return out;}
struct Secret {Bytes b;~Secret(){if(!b.empty())lt_crypto::wipe(b.data(),static_cast<uint32_t>(b.size()));}};
Secret open(const LT_CKey *own,const LT_CKey *peer,const uint8_t *p,uint32_t n){Secret out;out.b.resize(60000);uint32_t used=0;ok(LT_COpen(own,peer,p,n,out.b.data(),60000,&used));out.b.resize(used);return out;}
void identity(const LT_IPContainer *d,const std::string &peer){need(integer(d,"VER")==3);auto u=field(d,"UID");need(u.length==peer.size()&&!std::memcmp(u.data,peer.data(),u.length));need(integer(d,"PKT")>0&&integer(d,"PKT")<=INT32_MAX);}
Dict inner(const std::string &local,uint32_t packet,uint32_t command,uint32_t flags,const std::string &body){auto d=make();num(d.get(),"VER",3);num(d.get(),"PKT",packet);put(d.get(),"UID",local);put(d.get(),"HID","LanTrans-Mac");num(d.get(),"CMD",command);num(d.get(),"FLG",flags);put(d.get(),"BODY",body);return d;}
void closeFD(int &fd){if(fd>=0){close(fd);fd=-1;}}
void nonblock(int fd){need(fcntl(fd,F_SETFL,fcntl(fd,F_GETFL)|O_NONBLOCK)==0,2);int no=1;need(!setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&no,sizeof(no)),2);}
int directory(const std::string &path){need(!path.empty()&&path[0]=='/',4);int fd=::open("/",O_RDONLY|O_DIRECTORY);need(fd>=0,4);size_t begin=1;try{while(begin<path.size()){auto end=path.find('/',begin);if(end==std::string::npos)end=path.size();auto item=path.substr(begin,end-begin);need(!item.empty()&&item!="."&&item!="..",4);int next=openat(fd,item.c_str(),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);need(next>=0,4);closeFD(fd);fd=next;begin=end+1;}return fd;}catch(...){closeFD(fd);throw;}}
std::pair<std::string,std::string> pathParts(const std::string &p){auto i=p.rfind('/');need(i!=std::string::npos&&i+1<p.size(),4);auto name=p.substr(i+1);need(name!="."&&name!=".."&&name.size()<=255,4);return {i?p.substr(0,i):"/",name};}
Bytes base64(const std::string &s){need(!s.empty()&&s.size()%4==0&&s.size()<=12000);const std::string alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";Bytes out;for(size_t i=0;i<s.size();i+=4){uint32_t v=0;unsigned pads=0;for(unsigned j=0;j<4;++j){char c=s[i+j];if(c=='='){need(i+4==s.size()&&j>=2);++pads;v<<=6;}else{need(!pads);auto n=alphabet.find(c);need(n<64);v=(v<<6)|static_cast<uint32_t>(n);}}need(pads<=2);if(pads==2)need((v&0xffff)==0);if(pads==1)need((v&255)==0);out.push_back(static_cast<uint8_t>(v>>16));if(pads<2)out.push_back(static_cast<uint8_t>(v>>8));if(!pads)out.push_back(static_cast<uint8_t>(v));}return out;}
uint64_t number(const std::string &s,unsigned base){need(!s.empty()&&s.size()<=16);uint64_t n=0;for(auto c:s){unsigned a=c>='0'&&c<='9'?c-'0':c>='a'&&c<='f'?c-'a'+10:c>='A'&&c<='F'?c-'A'+10:99;need(a<base&&n<=(UINT64_MAX-a)/base);n=n*base+a;}return n;}
std::vector<std::string> split(const std::string &s){std::vector<std::string> a;size_t start=0;for(size_t i=0;i<s.size();++i)if(s[i]==':'){a.push_back(s.substr(start,i-start));start=i+1;}a.push_back(s.substr(start));return a;}
LT_FRequest request(const uint8_t *p,uint32_t n,const LT_CKey *own,const LT_CKey *trusted,const std::string &peer){LT_FRequest out={};if(n>=4&&!std::memcmp(p,"IP2:",4)){auto plain=open(own,trusted,p,n);auto d=parse(plain.b.data(),static_cast<uint32_t>(plain.b.size()));identity(d.get(),peer);auto flags=integer(d.get(),"FLG");need((flags&0xc00800)==0xc00800&&!(flags&0x4000000));auto b=field(d.get(),"BODY");ok(LT_FRequestParse(b.data,b.length,static_cast<uint32_t>(integer(d.get(),"CMD")),static_cast<uint32_t>(integer(d.get(),"PKT")),&out));return out;}
 LT_WirePacket w={};ok(LT_WireParseV1(p,n,&w));need(!w.extension.length&&w.sequence&&w.sequence<=INT32_MAX);need(std::string(reinterpret_cast<const char *>(p+w.sequence_text.offset),w.sequence_text.length)==std::to_string(w.sequence));need(w.user.length==peer.size()&&!std::memcmp(p+w.user.offset,peer.data(),peer.size()));need((w.command&0xc00800)==0xc00800&&!(w.command&0x4000000));auto a=split(std::string(reinterpret_cast<const char *>(p+w.body.offset),w.body.length));need(a.size()==4);auto caps=number(a[0],16);need(caps==0x41900004);auto wrapped=base64(a[1]),cipher=base64(a[2]),signature=base64(a[3]);need(wrapped.size()==256&&signature.size()==256&&!cipher.empty()&&cipher.size()%16==0&&cipher.size()<=1024);std::array<uint8_t,32> key={};need(lt_crypto::backend::unwrap(own,wrapped.data(),key.data()));std::array<uint8_t,16> iv={};auto packet=std::to_string(w.sequence);std::memcpy(iv.data(),packet.data(),packet.size());Secret body;body.b.resize(cipher.size());size_t used=0;auto code=CCCrypt(kCCDecrypt,kCCAlgorithmAES,kCCOptionPKCS7Padding,key.data(),32,iv.data(),cipher.data(),cipher.size(),body.b.data(),body.b.size(),&used);lt_crypto::wipe(key.data(),32);need(code==kCCSuccess&&used&&used<=257);body.b.resize(used);need(body.b.back()==0&&lt_crypto::backend::verify(trusted,body.b.data(),static_cast<uint32_t>(used),signature.data()));ok(LT_FRequestParse(body.b.data(),static_cast<uint32_t>(used-1),w.command&255,w.sequence,&out));return out;
}
}
struct Engine::State {
 lt_session::Worker &host;std::string local,peer;const LT_CKey *own,*trusted;sockaddr_in remote={};int udp=-1,listener=-1,tcp=-1,file=-1,dir=-1;bool supported,receiving=false,connecting=false,streaming=false;uint64_t id=0,done=0,created=0,lastIO=0,lastProgress=0;uint32_t offer=0,requestPacket=0,attempt=0;LT_FMeta meta={};LT_FGrant grant={};struct stat source={};std::string finalName,tempName;Bytes input,output,offerWire;size_t outputAt=0;uint64_t outputPayload=0;LT_MacCtr *ctr=nullptr;uint32_t headerLength=0;Bytes header;
 State(lt_session::Worker &h,const std::string &l,const std::string &p,const LT_CKey *o,const LT_CKey *t,uint32_t address,uint16_t port,uint16_t bindPort,int udpSocket,bool caps):host(h),local(l),peer(p),own(o),trusted(t),supported(caps){udp=udpSocket;remote.sin_family=AF_INET;remote.sin_addr.s_addr=address;remote.sin_port=htons(port);if(!supported)return;listener=socket(AF_INET,SOCK_STREAM,0);if(listener<0){supported=false;return;}int reuse=1;setsockopt(listener,SOL_SOCKET,SO_REUSEADDR,&reuse,sizeof(reuse));sockaddr_in localAddress={};localAddress.sin_family=AF_INET;localAddress.sin_port=htons(bindPort);
#ifdef LANTRANS_CHAT_TEST
 if(host.options.testing)localAddress.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
#endif
 if(bind(listener,reinterpret_cast<sockaddr *>(&localAddress),sizeof(localAddress))||listen(listener,4)){closeFD(listener);supported=false;return;}nonblock(listener);
 }
 ~State(){try{if(id)event(6,0);}catch(...){host.stop=2;}reset();closeFD(listener);}
 void event(uint32_t status,int code){if(!host.fileEvent(id,status,receiving?0:1,meta.size,done,meta.name,meta.name_length,code))host.stop=2;}
 void cleanupPart(){if(dir>=0&&!tempName.empty()){struct stat a={},b={};if(file>=0&&!fstat(file,&a)&&!fstatat(dir,tempName.c_str(),&b,AT_SYMLINK_NOFOLLOW)&&a.st_dev==b.st_dev&&a.st_ino==b.st_ino)unlinkat(dir,tempName.c_str(),0);}tempName.clear();}
 void closeConnection(){closeFD(tcp);connecting=streaming=false;input.clear();output.clear();outputAt=0;outputPayload=0;header.clear();headerLength=0;if(ctr){LT_MacCtrFree(ctr);ctr=nullptr;}}
 void reset(){LT_FGrantEnd(&grant);cleanupPart();closeConnection();closeFD(file);closeFD(dir);id=0;offer=0;offerWire.clear();finalName.clear();done=0;meta={};attempt=0;}
 void terminal(uint32_t status,int code=0){event(status,code);reset();}
 void sendUDP(const Bytes &b){need(sendtoUDP(b),2);}
 bool sendtoUDP(const Bytes &b){auto n=sendto(udp,b.data(),b.size(),0,reinterpret_cast<sockaddr *>(&remote),sizeof(remote));return n==static_cast<ssize_t>(b.size());}
 void cipher(const uint8_t key[32],uint32_t packet){uint8_t iv[16]={};auto text=std::to_string(packet);std::memcpy(iv,text.data(),text.size());ok(LT_MacFileCtrCreate(key,iv,&ctr));}
 Bytes crypt(const uint8_t *p,uint32_t n){Bytes b(n);uint32_t used=0;ok(LT_MacCtrUpdate(ctr,p,n,b.data(),n,&used));need(used==n);return b;}
 void offerSource(const lt_session::Command &c,uint64_t now){if(id){uint64_t old=id;id=c.request;host.fileEvent(id,7,1,0,0,nullptr,0,8);id=old;return;}id=c.request;receiving=false;created=lastIO=now;try{need(supported,7);std::string path(c.bytes.begin(),c.bytes.end());auto parts=pathParts(path);need(!LT_FName(reinterpret_cast<const uint8_t *>(parts.second.data()),static_cast<uint32_t>(parts.second.size())),1);dir=directory(parts.first);file=openat(dir,parts.second.c_str(),O_RDONLY|O_NOFOLLOW|O_CLOEXEC|O_NONBLOCK);need(file>=0,1);need(!fstat(file,&source)&&S_ISREG(source.st_mode)&&source.st_size>=0,1);need(static_cast<uint64_t>(source.st_size)<=64ULL*1024*1024*1024,9);meta.size=static_cast<uint64_t>(source.st_size);meta.mtime=static_cast<uint64_t>(std::max<time_t>(0,source.st_mtime));meta.file_id=randomPacket();meta.name_length=static_cast<uint32_t>(parts.second.size());std::memcpy(meta.name,parts.second.data(),meta.name_length);offer=randomPacket();ok(LT_FGrantBegin(&grant,host.generation,id,offer,meta.file_id,now));auto d=inner(local,offer,0x20,0xe00100,"");auto f=make();num(f.get(),"FI",meta.file_id);put(f.get(),"FN",meta.name,meta.name_length);num(f.get(),"FS",static_cast<int64_t>(meta.size));num(f.get(),"MT",static_cast<int64_t>(meta.mtime));num(f.get(),"FA",1);auto list=make(LT_IP_LIST);ok(LT_IPPutContainer(list.get(),nullptr,0,f.get(),LT_IP_DICT));ok(LT_IPPutContainer(d.get(),reinterpret_cast<const uint8_t *>("FILE"),4,list.get(),LT_IP_LIST));offerWire=seal(own,trusted,pack(d.get()));event(1,0);sendUDP(offerWire);attempt=1;}catch(const Error &e){terminal(7,e.code==4?1:e.code);} }
 void save(const lt_session::Command &c,uint64_t now){if(!id||!receiving||file>=0||c.request!=id)return;try{auto parts=pathParts(std::string(c.bytes.begin(),c.bytes.end()));dir=directory(parts.first);struct stat exists={};need(fstatat(dir,parts.second.c_str(),&exists,AT_SYMLINK_NOFOLLOW)<0&&errno==ENOENT,4);finalName=parts.second;tempName=".LanTrans-"+hex(randomPacket())+"-"+hex(randomPacket())+".part";file=openat(dir,tempName.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600);need(file>=0,4);tcp=socket(AF_INET,SOCK_STREAM,0);need(tcp>=0,2);nonblock(tcp);int result=connect(tcp,reinterpret_cast<sockaddr *>(&remote),sizeof(remote));need(!result||errno==EINPROGRESS,2);connecting=result!=0;std::array<uint8_t,32> key={};need(lt_crypto::backend::random(key.data(),32));requestPacket=randomPacket();std::string keyText;for(auto b:key){keyText+="0123456789abcdef"[b>>4];keyText+="0123456789abcdef"[b&15];}uint32_t mode=meta.size?0x60:0x62;auto body=hex(offer)+":"+hex(meta.file_id)+":"+(mode==0x60?"0:":"")+"900000:"+keyText+":"+hex(requestPacket);auto d=inner(local,requestPacket,mode,0xc00800,body);output=seal(own,trusted,pack(d.get()));cipher(key.data(),requestPacket);lt_crypto::wipe(key.data(),32);lt_crypto::wipe(keyText.data(),static_cast<uint32_t>(keyText.size()));lt_crypto::wipe(body.data(),static_cast<uint32_t>(body.size()));headerLength=mode==0x62?4:0;created=lastIO=now;streaming=true;event(3,0);}catch(const Error &e){terminal(7,e.code);} }
 bool receive(const uint8_t *p,uint32_t n,uint64_t now){if(!supported)return false;try{auto plain=open(own,trusted,p,n);auto d=parse(plain.b.data(),static_cast<uint32_t>(plain.b.size()));uint32_t idx=0;if(LT_IPFind(d.get(),reinterpret_cast<const uint8_t *>("FILE"),4,&idx))return false;identity(d.get(),peer);need(integer(d.get(),"CMD")==0x20&&(integer(d.get(),"FLG")&0xe00000)==0xe00000);uint32_t pkt=static_cast<uint32_t>(integer(d.get(),"PKT"));if(id){if(receiving&&offer==pkt)ack(pkt);return true;}if(std::find(recent.begin(),recent.end(),pkt)!=recent.end()){ack(pkt);return true;}LT_IPContainer *raw=nullptr;ok(LT_IPReadContainer(d.get(),idx,LT_IP_LIST,&raw));Dict list(raw,LT_IPFree);uint32_t count=0;ok(LT_IPCount(list.get(),&count));need(count==1);raw=nullptr;ok(LT_IPReadContainer(list.get(),0,LT_IP_DICT,&raw));Dict item(raw,LT_IPFree);LT_FMeta m={};auto name=field(item.get(),"FN");need(!LT_FName(name.data,name.length));auto fi=integer(item.get(),"FI");need(fi<=UINT32_MAX&&(integer(item.get(),"FA")&255)==1);m.file_id=static_cast<uint32_t>(fi);auto fs=field(item.get(),"FS"),mt=field(item.get(),"MT");m.size=number(std::string(reinterpret_cast<const char *>(fs.data),fs.length),16);m.mtime=number(std::string(reinterpret_cast<const char *>(mt.data),mt.length),16);m.name_length=name.length;std::memcpy(m.name,name.data,name.length);meta=m;receiving=true;id=(uint64_t(1)<<63)|host.nextTransfer++;offer=pkt;created=lastIO=now;recent.push_back(pkt);if(recent.size()>512)recent.erase(recent.begin());ack(pkt);if(meta.size>64ULL*1024*1024*1024)terminal(7,9);else event(2,0);return true;}catch(...){return false;}}
 std::vector<uint32_t> recent;
 void ack(uint32_t pkt){auto s="1:"+std::to_string(randomPacket())+":"+local+":LanTrans-Mac:33:"+std::to_string(pkt);Bytes b(s.begin(),s.end());b.push_back(0);sendUDP(b);}
 void authorize(uint64_t now){auto r=request(input.data(),static_cast<uint32_t>(input.size()),own,trusted,peer);need(id&&!receiving&&file>=0&&!streaming&&r.offer==offer&&r.file_id==meta.file_id );ok(LT_FGrantAuthorize(&grant,&r,host.generation,id,now));cipher(r.key,r.packet);lt_crypto::wipe(r.key,32);input.clear();streaming=true;lastIO=now;offerWire.clear();if(r.mode==0x62){std::string h="0000:"+std::string(reinterpret_cast<const char *>(meta.name),meta.name_length)+":"+hex(meta.size)+":1:14="+hex(meta.mtime)+":";auto size=hex(h.size());need(size.size()<=4);h.replace(0,4,std::string(4-size.size(),'0')+size);output=crypt(reinterpret_cast<const uint8_t *>(h.data()),static_cast<uint32_t>(h.size()));}event(3,0);}
 bool requestComplete(){if(input.size()>=4&&!std::memcmp(input.data(),"IP2:",4)){auto colon=std::find(input.begin()+4,input.end(),':');if(colon==input.end())return false;auto size=number(std::string(input.begin()+4,colon),16);need(size<=60000);auto prefix=static_cast<size_t>(colon-input.begin()+1);need(size+prefix+2<=60000);return input.size()>=prefix+size+2;}return !input.empty()&&input.back()==0;}
 void progress(uint64_t now){if(now>=lastProgress+100){event(3,0);lastProgress=now;}}
 void commit(){need(fsync(file)==0,4);struct stat a={},b={};need(!fstat(file,&a)&&!fstatat(dir,tempName.c_str(),&b,AT_SYMLINK_NOFOLLOW)&&S_ISREG(b.st_mode)&&a.st_ino==b.st_ino&&a.st_dev==b.st_dev,4);need(!linkat(dir,tempName.c_str(),dir,finalName.c_str(),0),4);cleanupPart();terminal(5);}
 void tick(uint64_t now){
  if(listener>=0&&tcp<0){sockaddr_in from={};socklen_t len=sizeof(from);int accepted=accept(listener,reinterpret_cast<sockaddr *>(&from),&len);if(accepted>=0){if(!id||receiving||from.sin_addr.s_addr!=remote.sin_addr.s_addr)close(accepted);else{tcp=accepted;try{nonblock(tcp);lastIO=now;}catch(...){closeConnection();}}}}
  if(!id)return;
  try{
   if(now-created>=120000||((streaming||tcp>=0)&&now-lastIO>=10000)){terminal(7,5);return;}
   if(!receiving&&!streaming&&attempt<4&&now-created>=std::array<uint64_t,4>{0,1000,3000,7000}[attempt]){sendUDP(offerWire);++attempt;}
   if(tcp<0)return;
   if(streaming)progress(now);
   fd_set rd,wr;FD_ZERO(&rd);FD_ZERO(&wr);FD_SET(tcp,&rd);if(connecting||outputAt<output.size()||(!receiving&&streaming))FD_SET(tcp,&wr);timeval zero={0,0};int selected=select(tcp+1,&rd,&wr,nullptr,&zero);need(selected>=0||errno==EINTR,2);if(selected<=0)return;
   if(connecting){if(!FD_ISSET(tcp,&wr))return;int error=0;socklen_t size=sizeof(error);need(!getsockopt(tcp,SOL_SOCKET,SO_ERROR,&error,&size)&&!error,2);connecting=false;lastIO=now;}
   if(!receiving&&!streaming){if(!FD_ISSET(tcp,&rd))return;uint8_t b[4096];auto n=recv(tcp,b,sizeof(b),0);if(n<=0){if(n<0&&(errno==EAGAIN||errno==EINTR))return;closeConnection();return;}lastIO=now;need(input.size()+static_cast<size_t>(n)<=60000);input.insert(input.end(),b,b+n);try{if(requestComplete())authorize(now);}catch(...){if(grant.phase==2&&!streaming)terminal(7,3);else closeConnection();}return;}
   if(outputAt<output.size()&&FD_ISSET(tcp,&wr)){auto n=send(tcp,output.data()+outputAt,output.size()-outputAt,0);if(n<0&&(errno==EAGAIN||errno==EINTR))return;need(n>0,2);outputAt+=static_cast<size_t>(n);lastIO=now;if(outputAt<output.size())return;output.clear();outputAt=0;done+=outputPayload;outputPayload=0;progress(now);}
   if(!output.empty())return;
   if(receiving){if(!FD_ISSET(tcp,&rd))return;uint8_t b[32768];uint64_t remaining=headerLength?headerLength-header.size():meta.size-done;need(remaining>0,3);auto n=recv(tcp,b,static_cast<size_t>(std::min<uint64_t>(sizeof(b),remaining)),0);if(n<0&&(errno==EAGAIN||errno==EINTR))return;need(n>0,2);lastIO=now;Secret plaintext;plaintext.b=crypt(b,static_cast<uint32_t>(n));auto &plain=plaintext.b;if(headerLength){header.insert(header.end(),plain.begin(),plain.end());if(header.size()==4&&headerLength==4){headerLength=static_cast<uint32_t>(number(std::string(header.begin(),header.end()),16));need(headerLength>=8&&headerLength<=8192);}if(header.size()==headerLength){ok(LT_FHeaderCheck(header.data(),headerLength,&meta));headerLength=0;header.clear();if(!meta.size){commit();return;}}}else{size_t at=0;while(at<plain.size()){auto w=write(file,plain.data()+at,plain.size()-at);if(w<0&&errno==EINTR)continue;need(w>0,4);at+=static_cast<size_t>(w);}done+=plain.size();if(done==meta.size){commit();return;}progress(now);}lt_crypto::wipe(plain.data(),static_cast<uint32_t>(plain.size()));}
   else if(FD_ISSET(tcp,&wr)){struct stat current={};need(!fstat(file,&current)&&current.st_size==source.st_size&&current.st_mtimespec.tv_sec==source.st_mtimespec.tv_sec&&current.st_mtimespec.tv_nsec==source.st_mtimespec.tv_nsec&&current.st_ctimespec.tv_sec==source.st_ctimespec.tv_sec&&current.st_ctimespec.tv_nsec==source.st_ctimespec.tv_nsec,6);if(done==meta.size){terminal(4);return;}uint8_t b[32768];auto n=read(file,b,static_cast<size_t>(std::min<uint64_t>(sizeof(b),meta.size-done)));need(n>0,6);output=crypt(b,static_cast<uint32_t>(n));lt_crypto::wipe(b,sizeof(b));outputPayload=static_cast<uint64_t>(n);}
  }catch(const Error &e){terminal(7,e.code);}catch(...){terminal(7,2);}
 }
};
// File descriptors, streaming cryptor and disk I/O belong exclusively to this
// worker. The chat worker only authenticates/routs an offer and copies commands.
// Join precedes key destruction; no detached transfer can borrow expired keys.
struct Engine::Runner {
 State &s;std::mutex mutex;std::condition_variable wake;std::thread thread;
 struct Item {lt_session::Command command;Bytes packet;explicit Item(lt_session::Command::Kind k):command(k){}};
 std::deque<Item> queue;size_t queued=0;bool stop=false;std::atomic<bool> active{false};
 explicit Runner(State &v):s(v){}
 uint64_t now=0;std::chrono::steady_clock::time_point epoch;
 void start(uint64_t time){now=time;epoch=std::chrono::steady_clock::now();thread=std::thread([this]{loop();});}
 ~Runner(){{std::lock_guard<std::mutex> lock(mutex);stop=true;wake.notify_one();}if(thread.joinable())thread.join();}
 void loop()noexcept{
  for(;;){
   if(s.host.stop.load())break;
   std::deque<Item> work;
   {std::unique_lock<std::mutex> lock(mutex);wake.wait_for(lock,std::chrono::milliseconds(active?1:25),[&]{return stop||!queue.empty();});if(stop)break;work.swap(queue);queued=0;}
   const auto time=now+static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-epoch).count());
   try{
    for(auto &item:work){auto &c=item.command;using C=lt_session::Command;if(!item.packet.empty())s.receive(item.packet.data(),static_cast<uint32_t>(item.packet.size()),time);
     else if(c.kind==C::FileOffer)s.offerSource(c,time);
     else if(c.request==s.id){if(c.kind==C::FileSave)s.save(c,time);else if(c.kind==C::FileCancel)s.terminal(6);else if(c.kind==C::FileReject)s.terminal(8);}}
    s.tick(time);active=s.id!=0;
   }catch(...){if(s.id){try{s.terminal(7,2);}catch(...){s.host.stop=2;}}}
  }
 }
 bool enqueue(Item &&item){std::lock_guard<std::mutex> lock(mutex);const auto n=item.command.bytes.size()+item.packet.size();if(stop||queue.size()>=64||queued+n>1024*1024){s.host.stop=2;return false;}queued+=n;queue.push_back(std::move(item));wake.notify_one();return true;}
};
Engine::Engine(lt_session::Worker &h,const std::string &l,const std::string &p,const LT_CKey *o,const LT_CKey *t,uint32_t address,uint16_t port,uint16_t bindPort,int udpSocket,bool supported):state(std::make_unique<State>(h,l,p,o,t,address,port,bindPort,udpSocket,supported)),runner(std::make_unique<Runner>(*state)){}
Engine::~Engine()=default;
bool Engine::busy()const{return runner->active.load();}
bool Engine::supported()const{return state->supported;}
bool Engine::receive(const uint8_t *p,uint32_t n,uint64_t){
 if(!state->supported)return false;
 try{auto plain=open(state->own,state->trusted,p,n);auto d=parse(plain.b.data(),static_cast<uint32_t>(plain.b.size()));uint32_t i=0;if(LT_IPFind(d.get(),reinterpret_cast<const uint8_t *>("FILE"),4,&i))return false;
  Runner::Item item(lt_session::Command::Note);item.packet.assign(p,p+n);runner->enqueue(std::move(item));return true;
 }catch(...){return false;}
}
void Engine::command(const lt_session::Command &c,uint64_t){Runner::Item item(c.kind);item.command.request=c.request;item.command.bytes=c.bytes;runner->enqueue(std::move(item));}
void Engine::tick(uint64_t now){if(!runner->thread.joinable())runner->start(now);}
}
