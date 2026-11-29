#include "ChatStore.h"
#include "MacIdentity.h"
#include "../../shared/engine/Chat.h"
#include "../../shared/engine/CryptoBackend.h"
#include "../../shared/engine/DiscoveryWire.h"
#include "../../shared/engine/WirePacket.h"
#include <arpa/inet.h>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstring>
#include <fstream>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <thread>
#include <sys/socket.h>
#include <unistd.h>
namespace {
volatile sig_atomic_t cancelled=0;
void cancel(int){cancelled=1;}
using Bytes=std::vector<uint8_t>;
void require(bool b,const char *why){if(!b)throw std::runtime_error(why);}
uint64_t clockMs(){return static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());}
uint32_t randomPacket(){uint32_t n=0;require(lt_crypto::backend::random(reinterpret_cast<uint8_t *>(&n),4),"系统随机源失败");return 1+(n%1000000000);}
std::string hex(const uint8_t *p,size_t n){std::string out;for(size_t i=0;i<n;++i){out+="0123456789abcdef"[p[i]>>4];out+="0123456789abcdef"[p[i]&15];}return out;}
uint32_t hexInt(const std::string &s){require(!s.empty()&&s.size()<=8,"公钥字段格式错误");uint32_t n=0;for(char c:s){if(c>='A'&&c<='F')c=static_cast<char>(c-'A'+'a');const auto p=std::string("0123456789abcdef").find(c);require(p<16,"公钥字段格式错误");n=(n<<4)|static_cast<uint32_t>(p);}return n;}
lt_chat::Key publicKey(const std::string &body){
 const auto colon=body.find(':'),dash=body.find('-');require(colon!=std::string::npos&&dash!=std::string::npos&&dash>colon,"公钥格式错误");const auto caps=hexInt(body.substr(0,colon));require((caps&0x40100004)==0x40100004,"对端缺少所需密码学能力");require(hexInt(body.substr(colon+1,dash-colon-1))==65537,"不支持的 RSA 指数");auto text=body.substr(dash+1);require(text.size()==512,"不支持的 RSA 模数");Bytes der={0x30,0x82,1,0x0a,2,0x82,1,1,0};for(size_t i=0;i<text.size();i+=2)der.push_back(static_cast<uint8_t>(hexInt(text.substr(i,2))));der.insert(der.end(),{2,3,1,0,1});LT_CKey *key=nullptr;require(!LT_MacCryptoKeyImport(der.data(),static_cast<uint32_t>(der.size()),0,&key),"系统拒绝公钥");return lt_chat::Key(key,LT_MacCryptoKeyFree);
}
std::string safeDisplay(const uint8_t *p,uint32_t n){std::string s;for(uint32_t i=0;i<n;++i){auto c=p[i];if(c=='\n'||c=='\t'||c>=32){if(c!=127)s+=static_cast<char>(c);}else s+="?";}return s;}
struct Socket {int fd=-1;~Socket(){if(fd>=0)close(fd);}};
struct ChatDeleter {void operator()(LT_Chat *p)const{LT_ChatFree(p);}};
struct Report {
 std::string path,reason="startup_error";uint32_t discovered=0,exchanged=0,trusted=0,errors=0;LT_ChatStats stats={};int exit=1;
 ~Report(){std::ofstream f(path);f<<"reason="<<reason<<"\nexit="<<exit<<"\ndiscovery="<<discovered<<"\nkey_exchange="<<exchanged<<"\ntrust="<<trusted<<"\nverified_incoming="<<stats.received<<"\ncorrect_receipts="<<stats.delivered<<"\nduplicates="<<stats.duplicates<<"\nrejected="<<stats.rejected<<"\nconflicts="<<stats.conflicts<<"\ntimeouts="<<stats.timeouts<<"\npending="<<stats.pending<<"\nerrors="<<errors<<"\nwindows_ui=not_observed\n";}
};
int run(int argc,char **argv){
 // Production accepts only target IPv4, duration and report path. Test-only
 // root/identity/port arguments are compiled out of the actual user target.
 require(argc==4
#ifdef LANTRANS_CHAT_TEST
 ||argc==8
#endif
 ,"无效启动参数");
 Report report;report.path=argv[3];
 try {
  sockaddr_in destination={};destination.sin_family=AF_INET;destination.sin_port=htons(2425);require(inet_pton(AF_INET,argv[1],&destination.sin_addr)==1,"IPv4 无效");const auto first=ntohl(destination.sin_addr.s_addr)>>24;require(first&&first<224,"仅支持指定单播 IPv4");
  char *end=nullptr;const auto duration=std::strtoul(argv[2],&end,10);require(end&&!*end&&duration>=1&&duration<=900000,"运行时长超过范围");
  std::string local,storePath;uint16_t bindPort=2425;
#ifdef LANTRANS_CHAT_TEST
  if(argc==8){storePath=argv[4];local=argv[5];const auto bind=std::stoul(argv[6]),target=std::stoul(argv[7]);require(bind>0&&bind<=65535&&target>0&&target<=65535,"invalid test ports");bindPort=static_cast<uint16_t>(bind);destination.sin_port=htons(static_cast<uint16_t>(target));require(first==127,"test target must be loopback");}
  else
#endif
  {uint8_t token[68];uint32_t n=0;require(!LT_MacIdentityRead(token,68,&n),"无法读取本机稳定身份");local.assign(reinterpret_cast<char *>(token),68);storePath=lt_chat::productionStorePath();}
  lt_chat::Store store(storePath);uint8_t modulus[256];require(lt_crypto::backend::keyInfo(store.ownKey.get(),modulus),"无法读取本机公钥");const auto ownAnswer="40500004:10001-"+hex(modulus,256);
  Socket socket;socket.fd=::socket(AF_INET,SOCK_DGRAM,0);require(socket.fd>=0,"无法创建 UDP socket");int socketBuffer=131072;require(!setsockopt(socket.fd,SOL_SOCKET,SO_SNDBUF,&socketBuffer,sizeof(socketBuffer))&&!setsockopt(socket.fd,SOL_SOCKET,SO_RCVBUF,&socketBuffer,sizeof(socketBuffer)),"无法准备有界聊天 socket 缓冲");sockaddr_in bindAddress={};bindAddress.sin_family=AF_INET;bindAddress.sin_port=htons(bindPort);
#ifdef LANTRANS_CHAT_TEST
  if(argc==8)bindAddress.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
#endif
  require(!bind(socket.fd,reinterpret_cast<sockaddr *>(&bindAddress),sizeof(bindAddress)),"UDP 端口被占用或无法绑定");
  LT_DEndpoint endpoint={};std::memcpy(endpoint.address,&destination.sin_addr,4);endpoint.port=ntohs(destination.sin_port);
  auto send=[&](const uint8_t *p,size_t n){if(sendto(socket.fd,p,n,0,reinterpret_cast<sockaddr *>(&destination),sizeof(destination))!=static_cast<ssize_t>(n)){++report.errors;require(report.errors<20,"UDP 发送连续失败");}};
  uint32_t control=randomPacket();auto v1=[&](uint32_t command,const std::string &body){require(control<=INT32_MAX,"控制包号用尽");std::string text="1:"+std::to_string(control++)+":"+local+":LanTrans-Mac:"+std::to_string(command)+":"+body;Bytes b(text.begin(),text.end());b.push_back(0);send(b.data(),b.size());};
  const uint64_t start=clockMs();uint64_t nextDiscovery=0,nextRequest=0,lastAnswer=0,lastDiscoveryAnswer=0;uint64_t rejectedPackets=0;uint32_t ratePackets=0;uint64_t rateWindow=0;std::string peer,input;lt_chat::Key offered(nullptr,LT_MacCryptoKeyFree),trusted(nullptr,LT_MacCryptoKeyFree);std::unique_ptr<LT_Chat,ChatDeleter> chat;bool asking=false,stdinOpen=true;std::cout<<"LanTrans Mac CHAT DEV：首次公钥交换采用首次使用信任，不代表已认证硬件身份。\n使用 /quit 退出，Ctrl+C 取消；最长运行 "<<duration/1000<<" 秒。"<<std::endl;
  auto ready=[&](){LT_Chat *raw=nullptr;const auto n=randomPacket();require(!LT_ChatCreate(reinterpret_cast<const uint8_t *>(local.data()),static_cast<uint32_t>(local.size()),reinterpret_cast<const uint8_t *>(peer.data()),static_cast<uint32_t>(peer.size()),reinterpret_cast<const uint8_t *>("LanTrans-Mac"),12,&endpoint,store.ownKey.get(),trusted.get(),n,clockMs()-start,&raw),"无法创建聊天会话");chat.reset(raw);asking=false;report.trusted=1;std::cout<<"READY 已固定公钥，可以输入文本。送达仅为未签名传输回执，不代表已读。"<<std::endl;};
  while(!cancelled){const auto elapsed=clockMs()-start;if(elapsed>=duration){report.reason="deadline";report.exit=chat?0:3;break;}
   if(!report.discovered&&elapsed>=nextDiscovery){v1(1|0x03800000|0x00400000,"LanTrans Mac CHAT DEV");nextDiscovery=elapsed+1000;}
   if(report.discovered&&!chat&&!asking&&!offered&&elapsed>=nextRequest){v1(0x72,"40500004");nextRequest=elapsed+2000;}
   if(chat){require(!LT_ChatTick(chat.get(),elapsed),"会话时钟或队列错误");LT_ChatEvent event={};uint32_t n=0;while(!LT_ChatPeek(chat.get(),&event,nullptr,0,&n)){Bytes bytes(n);require(!LT_ChatPeek(chat.get(),&event,bytes.data(),n,&n),"无法读取会话事件");if(event.kind==LT_CHAT_SEND)send(bytes.data(),bytes.size());else if(event.kind==LT_CHAT_INCOMING)std::cout<<"收到："<<safeDisplay(bytes.data(),n)<<std::endl;else if(event.kind==LT_CHAT_PENDING_EVENT)std::cout<<"待发 #"<<event.packet<<std::endl;else if(event.kind==LT_CHAT_DELIVERED)std::cout<<"送达 #"<<event.packet<<std::endl;else if(event.kind==LT_CHAT_FAILED)std::cout<<"失败（回执超时）#"<<event.packet<<std::endl;require(!LT_ChatConsume(chat.get()),"无法消费会话事件");}LT_ChatStatus(chat.get(),&report.stats);}
   fd_set readers;FD_ZERO(&readers);FD_SET(socket.fd,&readers);if(stdinOpen)FD_SET(STDIN_FILENO,&readers);timeval wait={0,50000};const auto selected=select(socket.fd+1,&readers,nullptr,nullptr,&wait);if(selected<0){if(errno==EINTR)continue;throw std::runtime_error("socket select 失败");}
   if(stdinOpen&&FD_ISSET(STDIN_FILENO,&readers)){
    char buffer[1024];const auto count=read(STDIN_FILENO,buffer,sizeof(buffer));if(count<=0){stdinOpen=false;report.reason="input_closed";report.exit=130;break;}
    for(ssize_t i=0;i<count;++i){if(buffer[i]!='\n'){require(input.size()<LT_CHAT_BODY,"输入超过 16 KiB");input+=buffer[i];continue;}if(!input.empty()&&input.back()=='\r')input.pop_back();if(input=="/quit"){report.reason=chat?"quit":"quit_before_ready";report.exit=chat?0:3;cancelled=1;break;}
     if(asking){if(input!="yes"){report.reason="trust_declined";report.exit=130;cancelled=1;break;}store.accept(peer,lt_chat::exportPublic(offered.get()));trusted=std::move(offered);ready();}
     else if(chat){uint32_t id=0;const auto status=LT_ChatSend(chat.get(),reinterpret_cast<const uint8_t *>(input.data()),static_cast<uint32_t>(input.size()),clockMs()-start,&id);if(status)std::cout<<"发送被拒绝（格式、队列或包号限制），代码 "<<status<<std::endl;}
     else std::cout<<"等待目标发现/密钥交换，尚未发送。"<<std::endl;input.clear();}
   }
   if(!FD_ISSET(socket.fd,&readers))continue;
   uint8_t bytes[60001];sockaddr_in source={};iovec io={bytes,sizeof(bytes)};msghdr message={};message.msg_name=&source;message.msg_namelen=sizeof(source);message.msg_iov=&io;message.msg_iovlen=1;const auto length=recvmsg(socket.fd,&message,MSG_DONTWAIT);
   if(length<0){if(errno==EAGAIN||errno==EINTR)continue;if(++report.errors>=20)throw std::runtime_error("UDP 接收失败");continue;}
   if(message.msg_flags&MSG_TRUNC||length<=0||length>60000||source.sin_family!=AF_INET||source.sin_port!=destination.sin_port||source.sin_addr.s_addr!=destination.sin_addr.s_addr){++rejectedPackets;continue;}
   const auto n=static_cast<uint32_t>(length);const auto now=clockMs()-start;if(now-rateWindow>=1000){rateWindow=now;ratePackets=0;}if(++ratePackets>200){++rejectedPackets;std::this_thread::sleep_for(std::chrono::milliseconds(5));continue;}
   if(n>=4&&!std::memcmp(bytes,"IP2:",4)){if(chat)LT_ChatReceive(chat.get(),bytes,n,&endpoint,now);else ++rejectedPackets;continue;}
   LT_WirePacket wire={};if(LT_WireParseV1(bytes,n,&wire)){++rejectedPackets;continue;}const auto mode=wire.command&255;
   if(mode>=1&&mode<=4){LT_DEvent discovery={};if(n>4096||LT_DDecode(bytes,n,&endpoint,&discovery)||discovery.mode==2||discovery.mode==4){++rejectedPackets;continue;}const std::string identity(reinterpret_cast<char *>(discovery.token),68);if(!peer.empty()&&peer!=identity){++rejectedPackets;continue;}require((discovery.options&0x02400000)==0x02400000,"指定目标未声明现代加密聊天能力");peer=identity;report.discovered=1;if(mode==1&&(!lastDiscoveryAnswer||now>=lastDiscoveryAnswer+500)){v1(3|0x03c00000,"LanTrans Mac CHAT DEV");lastDiscoveryAnswer=now?now:1;}continue;}
   if(peer.empty()||wire.user.length!=68||std::memcmp(bytes+wire.user.offset,peer.data(),68)){++rejectedPackets;continue;}
   if(mode==0x21){if(chat)LT_ChatReceive(chat.get(),bytes,n,&endpoint,now);else ++rejectedPackets;continue;}
   if(mode==0x72){if(!lastAnswer||now>=lastAnswer+500){v1(0x73,ownAnswer);lastAnswer=now?now:1;}continue;}
   if(mode==0x73){try{auto candidate=publicKey(std::string(reinterpret_cast<char *>(bytes+wire.body.offset),wire.body.length));const auto der=lt_chat::exportPublic(candidate.get());if(chat||asking){require(der==lt_chat::exportPublic(chat?trusted.get():offered.get()),"同一 ID 公钥改变，聊天已阻断");continue;}report.exchanged=1;const auto known=store.check(peer,der);offered=std::move(candidate);if(known){trusted=std::move(offered);ready();}else{asking=true;std::cout<<"首次使用信任：对端公钥 SHA-256 "<<lt_chat::fingerprint(der)<<"\n请通过可信渠道核对；输入 yes 接受并固定，其他输入拒绝："<<std::endl;}}
    catch(const std::exception &){if(report.exchanged||asking||chat)throw; ++rejectedPackets;}continue;}
   ++rejectedPackets;
   // Receive only a bounded number per loop; normal deadline/inputs remain live.
  }
  if(chat)LT_ChatStatus(chat.get(),&report.stats);report.stats.rejected+=rejectedPackets;if(cancelled&&report.reason=="startup_error"){report.reason="cancelled";report.exit=130;}std::cout<<"结束："<<report.reason<<"；Windows 窗口观察需另行记录。"<<std::endl;return report.exit;
 }catch(const std::exception &e){++report.errors;report.reason="error";report.exit=1;std::cerr<<"CHAT DEV 错误："<<e.what()<<std::endl;return 1;}
}
}
int main(int argc,char **argv){std::signal(SIGINT,cancel);std::signal(SIGTERM,cancel);std::signal(SIGHUP,cancel);try{return run(argc,argv);}catch(const std::exception &){std::cerr<<"CHAT DEV 启动参数错误"<<std::endl;return 2;}}
