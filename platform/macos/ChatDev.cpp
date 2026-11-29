#include "MacSessionInternal.h"
#include "../../shared/engine/CryptoBackend.h"
#include <chrono>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <thread>
#include <sys/select.h>
#include <unistd.h>
namespace {
volatile sig_atomic_t cancelled=0;
void cancel(int){cancelled=1;}
void help(){std::cout<<"/status 查看阶段与计数；/help 帮助；/quit 退出；Ctrl+C 取消。\n空行不发送；正文最多 16 KiB，超长行丢弃后可继续输入。"<<std::endl;}
std::string display(const uint8_t *p,uint32_t n){std::string s;for(uint32_t i=0;i<n;++i){auto c=p[i];if(c==0xc2&&i+1<n&&p[i+1]>=0x80&&p[i+1]<=0x9f){s+='?';++i;}else if(c=='\n'||c=='\t'||(c>=32&&c!=127))s+=static_cast<char>(c);else s+='?';}return s;}
void status(LT_MSession *session){LT_MSSnapshot s={};LT_MSStatus(session,&s);std::cout<<"STATUS stage="<<lt_chat::stageName(static_cast<lt_chat::Stage>(s.phase))<<" last_success="<<lt_chat::stageName(static_cast<lt_chat::Stage>(s.last_success))<<" received="<<s.received<<" delivered="<<s.delivered<<" pending="<<s.pending<<" timeouts="<<s.timeouts<<" datagrams="<<s.datagrams<<" ignored="<<s.ignored<<" rejected="<<s.rejected<<std::endl;for(uint32_t i=0;i<s.outcome_count;++i)if(s.outcomes[i])std::cout<<"STATUS_REASON "<<lt_chat::outcomeName(static_cast<lt_chat::Outcome>(i))<<"="<<s.outcomes[i]<<std::endl;}
}
int main(int argc,char **argv){
 std::signal(SIGINT,cancel);std::signal(SIGTERM,cancel);std::signal(SIGHUP,cancel);
 bool valid=argc==4;
#ifdef LANTRANS_CHAT_TEST
 valid=valid||argc==8;
#endif
 if(!valid){std::cerr<<"CHAT DEV input_arguments_invalid"<<std::endl;return 2;}
 lt_session::Options options;options.reportPath=argv[3];options.displayName="LanTrans Mac CHAT DEV";
 char *end=nullptr;options.duration=std::strtoul(argv[2],&end,10);
 if(!end||*end||!options.duration||options.duration>900000){std::cerr<<"CHAT DEV input_duration_invalid"<<std::endl;return 1;}
#ifdef LANTRANS_CHAT_TEST
 if(argc==8){options.testing=true;options.testStore=argv[4];options.testToken=argv[5];options.testBind=static_cast<uint16_t>(std::strtoul(argv[6],nullptr,10));options.testTarget=static_cast<uint16_t>(std::strtoul(argv[7],nullptr,10));}
#endif
 LT_MSession *session=nullptr;uint64_t generation=0;
 if(lt_session::create(options,&session)||LT_MSConnect(session,reinterpret_cast<const uint8_t *>(argv[1]),static_cast<uint32_t>(std::strlen(argv[1])),&generation)){LT_MSFree(session);lt_chat::ChatReport report(options.reportPath);report.reason="input_ipv4_invalid";report.errorCode="input_ipv4_invalid";report.prepare();return report.finish(0); }
 bool introduced=false;
 bool stopped=false,discard=false;std::string input;int exitCode=1;
 for(;;){
  LT_MSEvent event={};uint32_t n=0;
  while(!LT_MSPeek(session,&event,nullptr,0,&n)){
   std::vector<uint8_t> bytes(n);LT_MSPeek(session,&event,bytes.data(),n,&n);LT_MSConsume(session,event.sequence);
   if(event.kind==LT_MS_PHASE&&event.phase==3&&!introduced){introduced=true;std::cout<<"LanTrans Mac CHAT DEV：首次使用信任不代表已认证硬件身份。"<<std::endl;help();}
   if(event.kind==LT_MS_TRUST)std::cout<<"首次使用信任：对端公钥 SHA-256 "<<std::string(bytes.begin(),bytes.end())<<"\n请通过可信渠道核对；输入 yes 接受并固定，其他普通文本拒绝。可用 /status、/help、/quit："<<std::endl;
   else if(event.kind==LT_MS_READY)std::cout<<"READY 已固定公钥，可以输入文本。送达仅为未签名传输回执，不代表已读。"<<std::endl;
   else if(event.kind==LT_MS_SENT)std::cout<<"待发 #"<<event.packet<<std::endl;
   else if(event.kind==LT_MS_RECEIVED)std::cout<<"收到："<<display(bytes.data(),n)<<std::endl;
   else if(event.kind==LT_MS_DELIVERED)std::cout<<"送达 #"<<event.packet<<std::endl;
   else if(event.kind==LT_MS_FAILED)std::cout<<"失败（回执超时）#"<<event.packet<<"；同端点对端恢复后可发新消息，旧失败消息不会复活。"<<std::endl;
   else if(event.kind==LT_MS_SEND_REJECTED)std::cout<<"发送被拒绝，可继续输入。"<<std::endl;
   else if(event.kind==LT_MS_CLOSED){exitCode=event.exit_code;const std::string reason(bytes.begin(),bytes.end());if(reason=="report_write_failed")std::cerr<<"CHAT DEV REPORT_WRITE_FAILED：报告保存失败。"<<std::endl;else std::cout<<"结束："<<reason<<"；Windows 窗口观察需另行记录。"<<std::endl;LT_MSFree(session);return exitCode;}
  }
  if(cancelled&&!stopped){LT_MSDisconnect(session,generation,LT_MS_CANCEL);stopped=true;}
  if(stopped){std::this_thread::sleep_for(std::chrono::milliseconds(10));continue;}
  fd_set readers;FD_ZERO(&readers);FD_SET(STDIN_FILENO,&readers);timeval wait={0,10000};
  if(select(STDIN_FILENO+1,&readers,nullptr,nullptr,&wait)<=0)continue;
  char buffer[1024];const auto count=read(STDIN_FILENO,buffer,sizeof(buffer));
  if(count<=0){LT_MSDisconnect(session,generation,LT_MS_INPUT_CLOSED);stopped=true;continue;}
  for(ssize_t i=0;i<count&&!stopped;++i){
   if(discard){if(buffer[i]=='\n')discard=false;continue;}
   if(buffer[i]!='\n'){
    if(input.size()==16384){lt_session::note(session,generation,lt_session::InputOversize);std::cout<<"输入超过 16 KiB，本行丢弃至换行；随后可继续。"<<std::endl;input.clear();discard=true;}else input+=buffer[i];continue;
   }
   if(!input.empty()&&input.back()=='\r')input.pop_back();
   if(input.empty())lt_session::note(session,generation,lt_session::InputEmpty);
   else if(LT_ChatValidText(reinterpret_cast<const uint8_t *>(input.data()),static_cast<uint32_t>(input.size()))){lt_session::note(session,generation,lt_session::InputInvalid);std::cout<<"输入不是有效 UTF-8 文本或含 NUL，已丢弃，可继续。"<<std::endl;}
   else if(input=="/status"){lt_session::note(session,generation,lt_session::StatusCommand);status(session);}
   else if(input=="/help"){lt_session::note(session,generation,lt_session::HelpCommand);help();}
   else if(input=="/quit"){LT_MSDisconnect(session,generation,LT_MS_DISCONNECT);stopped=true;}
   else if(input[0]=='/'){lt_session::note(session,generation,lt_session::UnknownCommand);std::cout<<"未知命令，可输入 /help。"<<std::endl;}
   else {LT_MSSnapshot s={};LT_MSStatus(session,&s);
    if(s.awaiting_trust)LT_MSTrust(session,generation,input=="yes"?1:0);
    else if(s.phase!=6){lt_session::note(session,generation,lt_session::InputNotReady);std::cout<<"等待目标发现/密钥交换，尚未发送。"<<std::endl;}
    else {uint64_t request=0;if(LT_MSSend(session,generation,reinterpret_cast<const uint8_t *>(input.data()),static_cast<uint32_t>(input.size()),&request))std::cout<<"发送被拒绝，可继续输入。"<<std::endl;}
   }
   if(!input.empty())lt_crypto::wipe(&input[0],static_cast<uint32_t>(input.size()));input.clear();
  }
  lt_crypto::wipe(buffer,sizeof(buffer));
 }
}
