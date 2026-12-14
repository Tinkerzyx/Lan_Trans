#include "MacFiles.h"
#include "MacFilePaths.h"
#ifdef LANTRANS_ORIGINAL_DIRECTORY
#include "ipmsg-core/CoreDirectorySink.h"
#include "ipmsg-core/CoreDirectoryProducer.h"
#endif
#include "MacCrypto.h"
#include "../../shared/engine/IPDict.h"
#include "../../shared/engine/WirePacket.h"
#include <CommonCrypto/CommonCryptor.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <netinet/tcp.h>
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
#include <mutex>
#include <condition_variable>
#include <deque>
#include <atomic>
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
void nonblock(int fd){need(fd>=0&&fd<FD_SETSIZE,2);need(fcntl(fd,F_SETFL,fcntl(fd,F_GETFL)|O_NONBLOCK)==0,2);int no=1;need(!setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&no,sizeof(no)),2);}
int directory(const std::string &path){int fd=lt_file_paths::openDirectory(path);need(fd>=0,4);return fd;}
std::pair<std::string,std::string> pathParts(const std::string &p){std::string parent,name;need(lt_file_paths::split(p,parent,name),4);return {parent,name};}
Bytes base64(const std::string &s){need(!s.empty()&&s.size()%4==0&&s.size()<=12000);const std::string alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";Bytes out;for(size_t i=0;i<s.size();i+=4){uint32_t v=0;unsigned pads=0;for(unsigned j=0;j<4;++j){char c=s[i+j];if(c=='='){need(i+4==s.size()&&j>=2);++pads;v<<=6;}else{need(!pads);auto n=alphabet.find(c);need(n<64);v=(v<<6)|static_cast<uint32_t>(n);}}need(pads<=2);if(pads==2)need((v&0xffff)==0);if(pads==1)need((v&255)==0);out.push_back(static_cast<uint8_t>(v>>16));if(pads<2)out.push_back(static_cast<uint8_t>(v>>8));if(!pads)out.push_back(static_cast<uint8_t>(v));}return out;}
uint64_t number(const std::string &s,unsigned base){need(!s.empty()&&s.size()<=16);uint64_t n=0;for(auto c:s){unsigned a=c>='0'&&c<='9'?c-'0':c>='a'&&c<='f'?c-'a'+10:c>='A'&&c<='F'?c-'A'+10:99;need(a<base&&n<=(UINT64_MAX-a)/base);n=n*base+a;}return n;}
Bytes hexBytes(const std::string &s){need(!s.empty()&&s.size()%2==0&&s.size()<=2048);Bytes out(s.size()/2);for(size_t i=0;i<out.size();++i)out[i]=static_cast<uint8_t>(number(s.substr(i*2,2),16));return out;}
std::vector<std::string> split(const std::string &s){std::vector<std::string> a;size_t start=0;for(size_t i=0;i<s.size();++i)if(s[i]==':'){a.push_back(s.substr(start,i-start));start=i+1;}a.push_back(s.substr(start));return a;}
struct RequestKey {
    std::array<uint8_t,32> bytes={};
    ~RequestKey(){lt_crypto::wipe(bytes.data(),32);}
};
LT_FRequest parseModernRequest(const uint8_t *bytes,uint32_t length,const LT_CKey *own,
                              const LT_CKey *trusted,const std::string &peer,uint32_t &observedCommand) {
    auto plain=open(own,trusted,bytes,length);
    auto message=parse(plain.b.data(),static_cast<uint32_t>(plain.b.size()));
    identity(message.get(),peer);
    const auto flags=integer(message.get(),"FLG");
    const auto command=integer(message.get(),"CMD");
    if(flags<=UINT32_MAX&&command<=UINT32_MAX)observedCommand=static_cast<uint32_t>(flags|command);
    need(flags<=UINT32_MAX&&(flags&0xc00800)==0xc00800&&!(flags&0x4000000));
    need(command==0x60||command==0x62);
    const auto body=field(message.get(),"BODY");
    LT_FRequest result={};
    ok(LT_FRequestParse(body.data,body.length,static_cast<uint32_t>(command),
                       static_cast<uint32_t>(integer(message.get(),"PKT")),&result));
    return result;
}
LT_FRequest parseLegacyRequest(const uint8_t *bytes,uint32_t length,const LT_CKey *own,
                              const LT_CKey *trusted,const std::string &peer,uint32_t &stage,uint32_t &observedCommand,uint32_t &observedSuite,uint32_t &observedPacket) {
    stage=RequestOuterRejected;
    LT_WirePacket wire={};
    ok(LT_WireParseV1(bytes,length,&wire));
    observedCommand=wire.command;observedPacket=wire.sequence;
    need(!wire.extension.length&&wire.sequence&&wire.sequence<=INT32_MAX);
    const auto packetText=std::to_string(wire.sequence);
    need(std::string(reinterpret_cast<const char *>(bytes+wire.sequence_text.offset),wire.sequence_text.length)==packetText);
    need(wire.user.length==peer.size()&&!std::memcmp(bytes+wire.user.offset,peer.data(),peer.size()));
    // Record only a bounded numeric suite, even when command flags reject.
    if(wire.body.length>=8){uint32_t suite=0;bool valid=true;for(unsigned i=0;i<8;i++){
        uint8_t c=bytes[wire.body.offset+i];unsigned n=c>='0'&&c<='9'?c-'0':c>='a'&&c<='f'?c-'a'+10:c>='A'&&c<='F'?c-'A'+10:99;
        if(n>=16){valid=false;break;}suite=(suite<<4)|n;
    }if(valid&&wire.body.length>8&&bytes[wire.body.offset+8]==':')observedSuite=suite;}
    need((wire.command&0xc00800)==0xc00800&&!(wire.command&0x4000000));
    stage=RequestEncodingRejected;
    const auto fields=split(std::string(reinterpret_cast<const char *>(bytes+wire.body.offset),wire.body.length));
    need(fields.size()==4);const auto suite=number(fields[0],16);need(suite==0x41900004||suite==0x40900004);
    const auto decode=suite==0x41900004?base64:hexBytes;
    const auto wrapped=decode(fields[1]),ciphertext=decode(fields[2]),signature=decode(fields[3]);
    need(wrapped.size()==256&&signature.size()==256&&!ciphertext.empty()&&ciphertext.size()%16==0&&ciphertext.size()<=1024);
    RequestKey session;
    stage=RequestRSARejected;
    need(lt_crypto::backend::unwrap(own,wrapped.data(),session.bytes.data()));
    stage=RequestCBCRejected;
    std::array<uint8_t,16> iv={};
    std::memcpy(iv.data(),packetText.data(),packetText.size());
    Secret body;
    body.b.resize(ciphertext.size());
    size_t used=0;
    const auto status=CCCrypt(kCCDecrypt,kCCAlgorithmAES,kCCOptionPKCS7Padding,
        session.bytes.data(),32,iv.data(),ciphertext.data(),ciphertext.size(),body.b.data(),body.b.size(),&used);
    need(status==kCCSuccess&&used&&used<=257);
    body.b.resize(used);
    stage=RequestSignatureRejected;
    need(body.b.back()==0&&lt_crypto::backend::verify(trusted,body.b.data(),static_cast<uint32_t>(used),signature.data()));
    LT_FRequest result={};
    stage=RequestFieldsRejected;
    ok(LT_FRequestParse(body.b.data(),static_cast<uint32_t>(used-1),wire.command&255,wire.sequence,&result));
    return result;
}
LT_FRequest request(const uint8_t *bytes,uint32_t length,const LT_CKey *own,
                    const LT_CKey *trusted,const std::string &peer,uint32_t &stage,uint32_t &observedCommand,uint32_t &observedSuite,uint32_t &observedPacket) {
    stage=RequestOuterRejected;
    if(length>=4&&!std::memcmp(bytes,"IP2:",4))return parseModernRequest(bytes,length,own,trusted,peer,observedCommand);
    return parseLegacyRequest(bytes,length,own,trusted,peer,stage,observedCommand,observedSuite,observedPacket);
}
}
#ifdef LANTRANS_IPCORE_TESTING
int testRequest(const uint8_t *p,uint32_t n,const LT_CKey *own,const LT_CKey *peerKey,const std::string &peer,uint32_t &stage,LT_FRequest *out,Trace *observed){
 *out={};uint32_t command=0,suite=0,packet=0;
 int result=0;try{*out=request(p,n,own,peerKey,peer,stage,command,suite,packet);}catch(...){result=3;}
 if(observed){*observed={};observed->command=command;observed->suite=suite;observed->packet=packet;observed->category=stage;}return result;
}
#endif
struct Engine::State {
 uint32_t observedCommand=0,observedSuite=0,lastTraceState=0,requestFormat=0,producerStatus=0;
 uint64_t lastTick=0,tickGap=0,producerMS=0;SendStats sender;DrainProgress drain;uint64_t drainSample=0,lastPositiveSend=0;
 Host &host;std::string local,peer;const LT_CKey *own,*trusted;sockaddr_in remote={};int udp=-1,listener=-1,tcp=-1,file=-1,dir=-1;bool bodyStarted=false,ownsListener=true,supported,receiving=false,connecting=false,streaming=false;uint64_t id=0,done=0,created=0,lastIO=0,lastProgress=0;uint32_t offer=0,requestPacket=0,attempt=0,nextOffer=randomPacket();LT_FMeta meta={};LT_FGrant grant={};struct stat source={};std::string finalName,tempName;Bytes input,output,offerWire;size_t outputAt=0;uint64_t outputPayload=0;LT_MacCtr *ctr=nullptr;uint32_t headerLength=0;Bytes header;
#ifdef LANTRANS_ORIGINAL_DIRECTORY
 std::unique_ptr<lt_directory::Sink> directorySink;
 std::unique_ptr<lt_directory::Producer> directoryProducer;
 std::unique_ptr<lt_directory::Stream> directoryStream;
 std::string directorySource;
 bool isDirectory()const{return (meta.attribute&255)==2;}
#else
 bool isDirectory()const{return false;}
#endif
 State(Host &h,const std::string &l,const std::string &p,const LT_CKey *o,const LT_CKey *t,uint32_t address,uint16_t port,uint16_t bindPort,int udpSocket,bool caps,int borrowedListener=-1):host(h),local(l),peer(p),own(o),trusted(t),supported(caps){udp=udpSocket;remote.sin_family=AF_INET;remote.sin_addr.s_addr=address;remote.sin_port=htons(port);if(!supported)return;if(borrowedListener==-2){ownsListener=false;return;}if(borrowedListener>=0){int type=0;socklen_t n=sizeof(type);need(borrowedListener<FD_SETSIZE&&fcntl(borrowedListener,F_GETFL,0)>=0&&(fcntl(borrowedListener,F_GETFL,0)&O_NONBLOCK)&&!getsockopt(borrowedListener,SOL_SOCKET,SO_TYPE,&type,&n)&&type==SOCK_STREAM,2);listener=borrowedListener;ownsListener=false;return;}listener=socket(AF_INET,SOCK_STREAM,0);if(listener<0){supported=false;return;}int reuse=1;setsockopt(listener,SOL_SOCKET,SO_REUSEADDR,&reuse,sizeof(reuse));sockaddr_in localAddress={};localAddress.sin_family=AF_INET;localAddress.sin_port=htons(bindPort);
 if(host.loopbackOnly())localAddress.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
 if(bind(listener,reinterpret_cast<sockaddr *>(&localAddress),sizeof(localAddress))||listen(listener,4)){closeFD(listener);supported=false;return;}try{nonblock(listener);}catch(...){closeFD(listener);throw;}
 }
 ~State(){try{if(id)event(6,0);}catch(...){host.fail();}reset();if(ownsListener)closeFD(listener);}
 void trace(uint32_t category,int32_t error=0){Trace t{};t.sender=sender;t.error=error;t.generation=host.generation();t.transfer=id;t.offer=offer;t.packet=requestPacket;t.command=observedCommand;t.suite=observedSuite;t.format=requestFormat;t.category=category;t.direction=receiving?0:1;t.done=done;t.total=meta.size;
 auto now=uint64_t(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());t.elapsed=created&&now>=created?now-created:0;
 if(category==203){t.idle_ms=now>=lastIO?now-lastIO:0;t.tick_gap_ms=tickGap;t.pending_bytes=output.size()-outputAt;t.output_offset=outputAt;t.output_payload=outputPayload;t.producer_status=producerStatus;t.producer_ms=producerMS;t.io_flags=(tcp>=0?1u:0u)|(connecting?2u:0u)|(streaming?4u:0u)|(receiving?8u:0u);
  const int savedErrno=errno;
  if(tcp>=0){fd_set wr;FD_ZERO(&wr);FD_SET(tcp,&wr);timeval zero={0,0};int selected=select(tcp+1,nullptr,&wr,nullptr,&zero);t.socket_writable=selected<0?2:FD_ISSET(tcp,&wr)?1:0;}
  if(tcp>=0){tcp_connection_info info{};socklen_t size=sizeof(info);if(!getsockopt(tcp,IPPROTO_TCP,TCP_CONNECTION_INFO,&info,&size)&&size==sizeof(info)){t.tcp_info_known=1;t.tcp_send_window=info.tcpi_snd_wnd;t.tcp_send_buffer=info.tcpi_snd_sbbytes;t.tcp_retransmit_bytes=info.tcpi_txretransmitbytes;t.tcp_rto_ms=info.tcpi_rto;}}
  errno=savedErrno;
 }
 try{host.trace(t);}catch(...){/* Diagnostic allocation failure must not change transfer state. */}}
 void diagnostic(uint32_t category,int error=0){host.diagnostic(category);trace(category,error);}
 void event(uint32_t status,int code){if(status!=3||lastTraceState!=3)trace(100+status,code);lastTraceState=status;if(!host.fileEvent(id,status,receiving?0:1,meta.size,done,meta.name,meta.name_length,code,meta.attribute))host.fail();}
 void cleanupPart(){if(dir>=0&&!tempName.empty()){struct stat a={},b={};if(file>=0&&!fstat(file,&a)&&!fstatat(dir,tempName.c_str(),&b,AT_SYMLINK_NOFOLLOW)&&a.st_dev==b.st_dev&&a.st_ino==b.st_ino)unlinkat(dir,tempName.c_str(),0);}tempName.clear();}
 void closeConnection(){closeFD(tcp);connecting=streaming=false;input.clear();output.clear();outputAt=0;outputPayload=0;header.clear();headerLength=0;if(ctr){LT_MacCtrFree(ctr);ctr=nullptr;}}
 void reset(){
#ifdef LANTRANS_ORIGINAL_DIRECTORY
 directorySink.reset();directoryProducer.reset();directoryStream.reset();directorySource.clear();
#endif
 LT_FGrantEnd(&grant);cleanupPart();closeConnection();closeFD(file);closeFD(dir);bodyStarted=false;sender={};drain={};drainSample=0;lastPositiveSend=0;producerStatus=0;producerMS=0;id=0;offer=0;offerWire.clear();finalName.clear();done=0;meta={};attempt=0;requestPacket=observedCommand=observedSuite=requestFormat=lastTraceState=0;}
 void terminal(uint32_t status,int code=0){if(status==7)diagnostic(TransferFailed,code);else if(status==4)diagnostic(TransferSent);else if(status==5)diagnostic(TransferSaved);event(status,code);reset();}
 void sendUDP(const Bytes &b){need(sendtoUDP(b),2);}
 bool sendtoUDP(const Bytes &b){return host.sendDatagram(udp,b.data(),static_cast<uint32_t>(b.size()),remote.sin_addr.s_addr,ntohs(remote.sin_port));}
 void cipher(const uint8_t key[32],uint32_t packet){uint8_t iv[16]={};auto text=std::to_string(packet);std::memcpy(iv,text.data(),text.size());ok(LT_MacFileCtrCreate(key,iv,&ctr));}
 Bytes crypt(const uint8_t *p,uint32_t n){Bytes b(n);uint32_t used=0;ok(LT_MacCtrUpdate(ctr,p,n,b.data(),n,&used));need(used==n);return b;}
 void offerSource(const lt_session::Command &command, uint64_t now) {
    if (id) {
        host.fileEvent(command.request,7,1,0,0,nullptr,0,8);
        return;
    }
    id=command.request;
    receiving=false;
    created=lastIO=now;
    try {
        need(supported,7);
        const std::string path(command.bytes.begin(),command.bytes.end());
        const auto parts=pathParts(path);
        need(!LT_FName(reinterpret_cast<const uint8_t *>(parts.second.data()),static_cast<uint32_t>(parts.second.size())),1);
        dir=directory(parts.first);
        file=openat(dir,parts.second.c_str(),O_RDONLY|O_NOFOLLOW|O_CLOEXEC|O_NONBLOCK);
        need(file>=0,1);
        need(!fstat(file,&source)&&source.st_size>=0,1);
        bool folder=false;
#ifdef LANTRANS_ORIGINAL_DIRECTORY
        folder=S_ISDIR(source.st_mode)&&command.kind==lt_session::Command::FileOffer;
        if(folder)directorySource=path;
#endif
        need(S_ISREG(source.st_mode)||folder,1);
        need(static_cast<uint64_t>(source.st_size)<=64ULL*1024*1024*1024,9);
        meta.size=folder?0:static_cast<uint64_t>(source.st_size);
#ifdef LANTRANS_ORIGINAL_DIRECTORY
        if(folder){try{meta.size=lt_directory::measureDirectory(file,[&]{return host.stopping();});}catch(...){throw Error{6};}}
#endif
        meta.mtime=static_cast<uint64_t>(std::max<time_t>(0,source.st_mtime));
        meta.file_id=randomPacket();
        std::string sourceName=parts.second;
#ifdef LANTRANS_ORIGINAL_DIRECTORY
        if(folder)sourceName=lt_directory::wireRootName(path);
#endif
        need(!LT_FName((const uint8_t*)sourceName.data(),uint32_t(sourceName.size())),1);
        meta.name_length=static_cast<uint32_t>(sourceName.size());
        std::memcpy(meta.name,sourceName.data(),meta.name_length);
        meta.attribute=(folder?2:1)|(command.kind==lt_session::Command::ImageOffer?LT_F_IMAGE:0);
        if(meta.attribute&LT_F_IMAGE)need(!LT_FImageValid(&meta),10);
        need(grant.used_count<LT_F_OFFERS&&nextOffer&&nextOffer<=INT32_MAX,12);
        offer=nextOffer++;
        ok(LT_FGrantBegin(&grant,host.generation(),id,offer,meta.file_id,now));
        auto message=inner(local,offer,0x20,0xe00100,"");
        auto fileInfo=make();
        num(fileInfo.get(),"FI",meta.file_id);
        put(fileInfo.get(),"FN",meta.name,meta.name_length);
        num(fileInfo.get(),"FS",static_cast<int64_t>(meta.size));
        num(fileInfo.get(),"MT",static_cast<int64_t>(meta.mtime));
        num(fileInfo.get(),"FA",meta.attribute);
        auto list=make(LT_IP_LIST);
        ok(LT_IPPutContainer(list.get(),nullptr,0,fileInfo.get(),LT_IP_DICT));
        ok(LT_IPPutContainer(message.get(),reinterpret_cast<const uint8_t *>("FILE"),4,list.get(),LT_IP_LIST));
        offerWire=seal(own,trusted,pack(message.get()));
        created=lastIO=now;
        event(1,0);
        need(host.sendOfferDatagram(udp,offerWire.data(),static_cast<uint32_t>(offerWire.size()),remote.sin_addr.s_addr,ntohs(remote.sin_port),id,offer),2);
        attempt=1;
    }catch(const Error &error){terminal(7,error.code==4?1:error.code);}
 }
 void save(const lt_session::Command &command,uint64_t now) {
    if(!id||!receiving||file>=0||streaming||command.request!=id)return;
    try {
#ifdef LANTRANS_ORIGINAL_DIRECTORY
        if(isDirectory()){
            try {directorySink=std::make_unique<lt_directory::Sink>(std::string(command.bytes.begin(),command.bytes.end()),std::string((char*)meta.name,meta.name_length));}
            catch(...){throw Error{4};}
        } else
#endif
        {
        const auto parts=pathParts(std::string(command.bytes.begin(),command.bytes.end()));
        dir=directory(parts.first);
        struct stat exists={};
        need(fstatat(dir,parts.second.c_str(),&exists,AT_SYMLINK_NOFOLLOW)<0&&errno==ENOENT,4);
        finalName=parts.second;
        tempName=".LanTrans-"+hex(randomPacket())+"-"+hex(randomPacket())+".part";
        file=openat(dir,tempName.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600);
        need(file>=0,4);
        }
        tcp=socket(AF_INET,SOCK_STREAM,0);
        need(tcp>=0,2);
        nonblock(tcp);
        const int connected=connect(tcp,reinterpret_cast<sockaddr *>(&remote),sizeof(remote));
        need(!connected||errno==EINPROGRESS,2);
        connecting=connected!=0;
        RequestKey key;
        need(lt_crypto::backend::random(key.bytes.data(),32));
        requestPacket=randomPacket(); // A fresh offer has its own request-number scope.
        std::string keyText;
        for(const auto byte:key.bytes){keyText+="0123456789abcdef"[byte>>4];keyText+="0123456789abcdef"[byte&15];}
        const uint32_t mode=(!isDirectory()&&meta.size)?0x60:0x62;
        auto body=hex(offer)+":"+hex(meta.file_id)+":"+(mode==0x60?"0:":"")+"900000:"+keyText+":"+hex(requestPacket);
        requestFormat=2;observedCommand=mode|0xc00800;observedSuite=0;
        auto message=inner(local,requestPacket,mode,0xc00800,body);
        output=seal(own,trusted,pack(message.get()));
        cipher(key.bytes.data(),requestPacket);
        lt_crypto::wipe(keyText.data(),static_cast<uint32_t>(keyText.size()));
        lt_crypto::wipe(body.data(),static_cast<uint32_t>(body.size()));
        headerLength=mode==0x62&&!isDirectory()?4:0;
        created=lastIO=now;
        streaming=true;
        event(3,0);
    }catch(const Error &error){terminal(7,error.code);}
 }
 bool receive(const uint8_t *bytes,uint32_t length,uint64_t now) {
    if(!supported)return false;
    try {
        auto plain=open(own,trusted,bytes,length);
        auto message=parse(plain.b.data(),static_cast<uint32_t>(plain.b.size()));
        uint32_t fileIndex=0;
        if(LT_IPFind(message.get(),reinterpret_cast<const uint8_t *>("FILE"),4,&fileIndex))return false;
        identity(message.get(),peer);
        need(integer(message.get(),"CMD")==0x20&&(integer(message.get(),"FLG")&0xe00000)==0xe00000);
        const auto packet=static_cast<uint32_t>(integer(message.get(),"PKT"));
        if(id){if(receiving&&offer==packet)ack(packet);return true;}
        if(std::find(recent.begin(),recent.end(),packet)!=recent.end()){ack(packet);return true;}
        LT_IPContainer *raw=nullptr;
        ok(LT_IPReadContainer(message.get(),fileIndex,LT_IP_LIST,&raw));
        Dict list(raw,LT_IPFree);
        uint32_t count=0;
        ok(LT_IPCount(list.get(),&count));
        need(count==1);
        raw=nullptr;
        ok(LT_IPReadContainer(list.get(),0,LT_IP_DICT,&raw));
        Dict item(raw,LT_IPFree);
        LT_FMeta incoming={};
        const auto name=field(item.get(),"FN");
        need(!LT_FName(name.data,name.length));
        const auto fileId=integer(item.get(),"FI"),attribute=integer(item.get(),"FA");
        need(fileId<=UINT32_MAX&&attribute<=UINT32_MAX);
#ifdef LANTRANS_ORIGINAL_DIRECTORY
        need((attribute&255)==1||((attribute&255)==2&&!(attribute&LT_F_IMAGE)));
#else
        need((attribute&255)==1);
#endif
        incoming.file_id=static_cast<uint32_t>(fileId);
        incoming.attribute=static_cast<uint32_t>(attribute);
        const auto size=field(item.get(),"FS"),mtime=field(item.get(),"MT");
        incoming.size=number(std::string(reinterpret_cast<const char *>(size.data),size.length),16);
        incoming.mtime=number(std::string(reinterpret_cast<const char *>(mtime.data),mtime.length),16);
        incoming.name_length=name.length;
        std::memcpy(incoming.name,name.data,name.length);
        meta=incoming;
        receiving=true;
        id=(uint64_t(1)<<63)|host.nextTransfer();
        offer=packet;
        created=lastIO=now;
        if(recent.size()>=LT_F_OFFERS){terminal(7,12);return true;}
        recent.push_back(packet); // Never evict and reuse a finished ID in this generation.
        ack(packet);
        if(meta.size>64ULL*1024*1024*1024)terminal(7,9);
        else if((meta.attribute&LT_F_IMAGE)&&LT_FImageValid(&meta))terminal(7,10);
        else event(2,0);
        return true;
    }catch(...){return false;}
 }
 std::vector<uint32_t> recent;
 void ack(uint32_t pkt){auto s="1:"+std::to_string(randomPacket())+":"+local+":LanTrans-Mac:33:"+std::to_string(pkt);Bytes b(s.begin(),s.end());b.push_back(0);sendUDP(b);}
 void authorize(uint64_t now) {
    observedCommand=observedSuite=0;requestFormat=input.size()>=4&&!memcmp(input.data(),"IP2:",4)?2:1;
    diagnostic(RequestComplete);
    uint32_t stage=RequestOuterRejected;
    LT_FRequest authenticated{};
    try { authenticated=request(input.data(),static_cast<uint32_t>(input.size()),own,trusted,peer,stage,observedCommand,observedSuite,requestPacket); }
    catch(...) {diagnostic(stage);throw;}
    requestPacket=authenticated.packet;
    try {
        need(id&&!receiving&&file>=0&&!streaming);
        need(!isDirectory()||authenticated.mode==0x62,3);
        ok(LT_FGrantAuthorize(&grant,&authenticated,host.generation(),id,now));
    } catch(...) {diagnostic(RequestGrantRejected);throw;}
    diagnostic(RequestAuthorized);
    cipher(authenticated.key,authenticated.packet);
    lt_crypto::wipe(authenticated.key,32);
    input.clear();
    streaming=true;
    lastIO=now;
    offerWire.clear();
#ifdef LANTRANS_ORIGINAL_DIRECTORY
    if(isDirectory()){
        need(authenticated.mode==0x62,3);
        directoryProducer=std::make_unique<lt_directory::Producer>(directorySource,file);
        directoryStream=std::make_unique<lt_directory::Stream>(std::string((char*)meta.name,meta.name_length));return;
    }
#endif
    if(authenticated.mode==0x62){
        std::string headerText="0000:"+std::string(reinterpret_cast<const char *>(meta.name),meta.name_length)+":"+
            hex(meta.size)+":"+hex(meta.attribute)+":14="+hex(meta.mtime)+":";
        const auto size=hex(headerText.size());
        need(size.size()<=4);
        headerText.replace(0,4,std::string(4-size.size(),'0')+size);
        output=crypt(reinterpret_cast<const uint8_t *>(headerText.data()),static_cast<uint32_t>(headerText.size()));
    }
    event(3,0);
 }
 bool requestComplete(){if(input.size()>=4&&!std::memcmp(input.data(),"IP2:",4)){auto colon=std::find(input.begin()+4,input.end(),':');if(colon==input.end())return false;auto size=number(std::string(input.begin()+4,colon),16);need(size<=60000);auto prefix=static_cast<size_t>(colon-input.begin()+1);need(size+prefix+2<=60000);return input.size()>=prefix+size+2;}return !input.empty()&&input.back()==0;}
 void progress(uint64_t now){if(now>=lastProgress+100){event(3,0);lastProgress=now;}}
 void commit(){need(fsync(file)==0,4);struct stat a={},b={};need(!fstat(file,&a)&&!fstatat(dir,tempName.c_str(),&b,AT_SYMLINK_NOFOLLOW)&&S_ISREG(b.st_mode)&&a.st_ino==b.st_ino&&a.st_dev==b.st_dev,4);need(!linkat(dir,tempName.c_str(),dir,finalName.c_str(),0),4);cleanupPart();terminal(5);}
 void tick(uint64_t now){
  tickGap=lastTick&&now>=lastTick?now-lastTick:0;lastTick=now;if(id&&!receiving&&streaming)sender.tick(tickGap,output.size()-outputAt);
  if(listener>=0&&tcp<0){sockaddr_in from={};socklen_t len=sizeof(from);int accepted=accept(listener,reinterpret_cast<sockaddr *>(&from),&len);if(accepted>=0){if(!id||receiving||from.sin_addr.s_addr!=remote.sin_addr.s_addr){trace(201,!id?1:receiving?2:3);close(accepted);}else{requestPacket=observedCommand=observedSuite=0;diagnostic(RequestAccepted);tcp=accepted;try{nonblock(tcp);lastIO=now;}catch(...){closeConnection();}}}}
  if(!id)return;
  try{
   // Local send() admission is not the only progress during TCP flow control.
   // Only a measured advance of enqueued-minus-buffered bytes renews liveness;
   // window changes, retransmissions and a successful observation do not.
   if(!receiving&&streaming&&lastPositiveSend&&now>=lastPositiveSend)sender.send_idle_max_ms=std::max(sender.send_idle_max_ms,now-lastPositiveSend);
   if(!receiving&&streaming&&tcp>=0&&now>=drainSample+250){
    drainSample=now;const int saved=errno;tcp_connection_info info{};socklen_t size=sizeof(info);
    if(!getsockopt(tcp,IPPROTO_TCP,TCP_CONNECTION_INFO,&info,&size)&&size==sizeof(info)){
     if(drain.observe(info.tcpi_snd_sbbytes)){lastIO=now;++sender.drain_updates;}
    }else drain.known=false;
    errno=saved;
   }
   if((!streaming&&now-created>=120000)||((streaming||tcp>=0)&&now-lastIO>=10000)){trace(203,5);terminal(7,5);return;}
   if(!receiving&&!streaming&&attempt<4&&now-created>=std::array<uint64_t,4>{0,1000,3000,7000}[attempt]){need(host.sendOfferDatagram(udp,offerWire.data(),static_cast<uint32_t>(offerWire.size()),remote.sin_addr.s_addr,ntohs(remote.sin_port),id,offer),2);++attempt;}
   if(tcp<0)return;
   if(streaming)progress(now);
   fd_set rd,wr;FD_ZERO(&rd);FD_ZERO(&wr);FD_SET(tcp,&rd);if(connecting||outputAt<output.size()||(!receiving&&streaming))FD_SET(tcp,&wr);timeval zero={0,0};int selected=select(tcp+1,&rd,&wr,nullptr,&zero);if(!receiving&&streaming)sender.selected(selected,selected>0&&FD_ISSET(tcp,&wr));need(selected>=0||errno==EINTR,2);if(selected<=0)return;
   if(connecting){if(!FD_ISSET(tcp,&wr))return;int error=0;socklen_t size=sizeof(error);need(!getsockopt(tcp,SOL_SOCKET,SO_ERROR,&error,&size)&&!error,2);connecting=false;lastIO=now;}
   if(!receiving&&!streaming){if(!FD_ISSET(tcp,&rd))return;uint8_t b[4096];auto n=recv(tcp,b,sizeof(b),0);if(n<=0){if(n<0&&(errno==EAGAIN||errno==EINTR))return;trace(202,n==0?0:errno);closeConnection();return;}lastIO=now;need(input.size()+static_cast<size_t>(n)<=60000);input.insert(input.end(),b,b+n);try{if(requestComplete())authorize(now);}catch(...){diagnostic(RequestRejected);if(grant.phase==2&&!streaming)terminal(7,3);else closeConnection();}return;}
   if(outputAt<output.size()&&FD_ISSET(tcp,&wr)){auto n=send(tcp,output.data()+outputAt,output.size()-outputAt,0);const int sendError=n<0?errno:0;if(!receiving){sender.sent(n,output.size()-outputAt,sendError);if(n>0){drain.enqueued+=static_cast<uint64_t>(n);lastPositiveSend=now;}}if(n<0&&(sendError==EAGAIN||sendError==EWOULDBLOCK||sendError==EINTR))return;need(n>0,2);if(outputPayload&&!bodyStarted){bodyStarted=true;diagnostic(BodyStarted);}outputAt+=static_cast<size_t>(n);lastIO=now;if(outputAt<output.size())return;output.clear();outputAt=0;done+=outputPayload;outputPayload=0;progress(now);}
   if(!output.empty())return;
#ifdef LANTRANS_ORIGINAL_DIRECTORY
   if(receiving&&directorySink){
    if(!FD_ISSET(tcp,&rd))return;uint8_t b[32768];ssize_t n=recv(tcp,b,sizeof(b),0);
    if(n<0&&(errno==EAGAIN||errno==EINTR))return;need(n>=0,2);lastIO=now;
    if(!n){if(!directorySink->finish(meta.size))throw Error{directorySink->error()};done=directorySink->completed();terminal(5);return;}
    Secret plain;try{plain.b=crypt(b,uint32_t(n));}catch(...){throw Error{18};}if(!directorySink->feed(plain.b.data(),uint32_t(plain.b.size())))throw Error{directorySink->error()};
    done=directorySink->completed();if(meta.size&&directorySink->total()>meta.size)throw Error{19};
    if(directorySink->rootClosed()){if(!directorySink->finish(meta.size))throw Error{directorySink->error()};terminal(5);return;}
    progress(now);return;
   }
#endif
   if(receiving){if(!FD_ISSET(tcp,&rd))return;uint8_t b[32768];uint64_t remaining=headerLength?headerLength-header.size():meta.size-done;need(remaining>0,3);auto n=recv(tcp,b,static_cast<size_t>(std::min<uint64_t>(sizeof(b),remaining)),0);if(n<0&&(errno==EAGAIN||errno==EINTR))return;need(n>0,2);lastIO=now;Secret plaintext;plaintext.b=crypt(b,static_cast<uint32_t>(n));auto &plain=plaintext.b;if(headerLength){header.insert(header.end(),plain.begin(),plain.end());if(header.size()==4&&headerLength==4){headerLength=static_cast<uint32_t>(number(std::string(header.begin(),header.end()),16));need(headerLength>=8&&headerLength<=8192);}if(header.size()==headerLength){ok(LT_FHeaderCheck(header.data(),headerLength,&meta));headerLength=0;header.clear();if(!meta.size){commit();return;}}}else{size_t at=0;while(at<plain.size()){auto w=write(file,plain.data()+at,plain.size()-at);if(w<0&&errno==EINTR)continue;need(w>0,4);at+=static_cast<size_t>(w);}done+=plain.size();if(done==meta.size){commit();return;}progress(now);}lt_crypto::wipe(plain.data(),static_cast<uint32_t>(plain.size()));}
#ifdef LANTRANS_ORIGINAL_DIRECTORY
   else if(directoryProducer&&FD_ISSET(tcp,&wr)){
    Bytes plain;auto producerStart=std::chrono::steady_clock::now();int status=directoryProducer->next(plain);
    producerMS=static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-producerStart).count());producerStatus=static_cast<uint32_t>(status);if(status==4)return;
    if(status==8){need(!directoryStream->finish(),directoryStream->error());need(done==meta.size,6);terminal(4);return;}
    need(status==0,status);uint32_t at=0;uint64_t payload=0;
    while(at<plain.size()){lt_directory::Stream::Event e;need(!directoryStream->feed(plain.data()+at,uint32_t(plain.size()-at),e)&&e.consumed,directoryStream->error()?directoryStream->error():13);at+=e.consumed;need(e.announced<=meta.size,6);payload+=e.bodyLength;}
    output=crypt(plain.data(),uint32_t(plain.size()));outputPayload=payload;lt_crypto::wipe(plain.data(),uint32_t(plain.size()));
   }
#endif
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
   if(s.host.stopping())break;
   std::deque<Item> work;
   {std::unique_lock<std::mutex> lock(mutex);wake.wait_for(lock,std::chrono::milliseconds(active?1:25),[&]{return stop||!queue.empty();});if(stop)break;work.swap(queue);queued=0;}
   const auto time=now+static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-epoch).count());
   try{
    for(auto &item:work){auto &c=item.command;using C=lt_session::Command;if(!item.packet.empty())s.receive(item.packet.data(),static_cast<uint32_t>(item.packet.size()),time);
     else if(c.kind==C::FileOffer||c.kind==C::ImageOffer)s.offerSource(c,time);
     else if(c.request==s.id){if(c.kind==C::FileSave)s.save(c,time);else if(c.kind==C::FileCancel)s.terminal(6);else if(c.kind==C::FileReject)s.terminal(8);}}
    s.tick(time);active=s.id!=0;
   }catch(...){if(s.id){try{s.terminal(7,2);}catch(...){s.host.fail();}}}
  }
 }
 bool enqueue(Item &&item){std::lock_guard<std::mutex> lock(mutex);const auto n=item.command.bytes.size()+item.packet.size();if(stop||queue.size()>=64||queued+n>1024*1024){s.host.fail();return false;}queued+=n;queue.push_back(std::move(item));wake.notify_one();return true;}
};
Engine::Engine(Host &h,const std::string &l,const std::string &p,const LT_CKey *o,const LT_CKey *t,uint32_t address,uint16_t port,uint16_t bindPort,int udpSocket,bool supported,int borrowedListener):state(std::make_unique<State>(h,l,p,o,t,address,port,bindPort,udpSocket,supported,borrowedListener)),runner(std::make_unique<Runner>(*state)){}
Engine::Engine(std::unique_ptr<Host> h,const std::string &l,const std::string &p,const LT_CKey *o,const LT_CKey *t,uint32_t address,uint16_t port,uint16_t bindPort,int udpSocket,bool supported):ownedHost(std::move(h)),state(std::make_unique<State>(*ownedHost,l,p,o,t,address,port,bindPort,udpSocket,supported)),runner(std::make_unique<Runner>(*state)){}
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
