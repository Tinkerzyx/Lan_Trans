// Dedicated TEST executable. Never linked into the production client.
#ifndef __APPLE__
#error This development UDP probe targets macOS BSD sockets only.
#endif
#ifdef LANTRANS_REAL_IDENTITY_PROBE
#include "ProbeSupport.h"
#include "../../platform/macos/MacIdentity.h"
#else
#include "TestSupport.h"
#endif
#include <arpa/inet.h>
#include <sys/socket.h>
#include <sys/select.h>
#include <sys/wait.h>
#include <unistd.h>
#include <fcntl.h>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <stdexcept>
#include <sstream>
#include <thread>
using namespace discovery_test;
namespace {
volatile std::sig_atomic_t stopped=0;
void interrupt(int) { stopped=1; }
void log(const std::string &s) {
    const std::string line=s+'\n';
    if(write(STDOUT_FILENO,line.data(),line.size())!=static_cast<ssize_t>(line.size()))
        throw std::runtime_error("cannot write TEST log");
}
uint64_t milliseconds() {
    return static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());
}
struct Socket {
    int fd=-1;
    LT_DEndpoint local={};
    explicit Socket(bool loopback) {
        fd=socket(AF_INET,SOCK_DGRAM,0);
        if (fd<0) throw std::runtime_error("socket: "+std::string(std::strerror(errno)));
        sockaddr_in address={}; address.sin_family=AF_INET; address.sin_addr.s_addr=htonl(loopback ? INADDR_LOOPBACK:INADDR_ANY);
        socklen_t length=sizeof(address);
        if(bind(fd,reinterpret_cast<sockaddr *>(&address),length)<0 || getsockname(fd,reinterpret_cast<sockaddr *>(&address),&length)<0 ||
           fd>=FD_SETSIZE || fcntl(fd,F_SETFL,O_NONBLOCK)<0) {
            const std::string error=std::strerror(errno); close(fd); fd=-1; throw std::runtime_error("bind/getsockname/nonblocking: "+error);
        }
        std::memcpy(local.address,&address.sin_addr,4); local.port=ntohs(address.sin_port);
    }
    ~Socket(){if(fd>=0)close(fd);}
    Socket(const Socket &)=delete;
    Socket &operator=(const Socket &)=delete;
};
std::string endpointText(const LT_DEndpoint &e) {
    char address[INET_ADDRSTRLEN]={};
    if(!inet_ntop(AF_INET,e.address,address,sizeof(address))) throw std::runtime_error("inet_ntop failed");
    return std::string(address)+":"+std::to_string(e.port);
}
struct Counters { uint32_t sent=0,received=0,invalid=0,unsupported=0,unrelated=0,skipped_broadcast=0; };
void sendBytes(int fd,const LT_DEndpoint &to,const std::vector<uint8_t> &bytes,Counters &counts) {
    sockaddr_in address={}; address.sin_family=AF_INET; address.sin_port=htons(to.port); std::memcpy(&address.sin_addr,to.address,4);
    const ssize_t n=sendto(fd,bytes.data(),bytes.size(),0,reinterpret_cast<sockaddr *>(&address),sizeof(address));
    if(n<0 || static_cast<size_t>(n)!=bytes.size()) throw std::runtime_error("sendto: "+std::string(std::strerror(errno)));
    ++counts.sent;
}
void sendEvent(int fd,const LT_DEndpoint &to,LT_DEvent profile,uint32_t mode,uint32_t packet,uint32_t format,Counters &counts) {
    profile.mode=mode; profile.packet=packet; sendBytes(fd,to,encode(profile,format),counts);
}
int loop(Socket &socket,const LT_DEndpoint *target,uint32_t role,uint32_t duration,bool scripted) {
    const uint32_t format=role==1?LT_D_V1:LT_D_IPDICT;
#ifdef LANTRANS_REAL_IDENTITY_PROBE
    LT_DEvent profile={}; profile.mode=1; profile.source=endpoint(socket.local.port);
    uint32_t tokenLength=0;
    const int32_t identityStatus=LT_MacIdentityRead(profile.token,68,&tokenLength);
    if(identityStatus || tokenLength!=68)throw std::runtime_error("machine identity failed, status="+std::to_string(identityStatus));
    const std::string host="MAC-REAL-DEV";std::memcpy(profile.host,host.data(),host.size());profile.host_length=static_cast<uint32_t>(host.size());
    const std::string initial="LanTrans Mac REAL DEV";
#else
    const uint32_t localId=1000+role, remoteId=1000+(role==1?2u:1u);
    auto profile=event(localId,1,socket.local.port);
    const std::string initial=(!scripted && target) ? "LanTrans Mac TEST":u8"同名测试设备";
#endif
    LT_Discovery *rawState=nullptr;ok(LT_DCreate(profile.token,68,0,&rawState));Owner state(rawState,LT_DFree);
    const std::string localToken(reinterpret_cast<const char *>(profile.token),68);
    profile.name_length=static_cast<uint32_t>(initial.size()); std::memcpy(profile.name,initial.data(),initial.size());
    Counters counts; uint32_t sequence=1;
    if(target) { ok(LT_DTarget(state.get(),target)); ok(LT_DRefresh(state.get(),0)); }
    const uint64_t start=milliseconds();
    bool duplicate=false,updated=false,malformed=false,exited=false,seenOnline=false,seenOffline=false,seenUpdated=false;
    bool logged=false,seenTarget=false; LT_DContact previous={};
    { std::ostringstream line; line<<"TEST discovery probe pid="<<getpid()<<" role="<<role<<" endpoint="<<endpointText(socket.local)<<" identity="<<localToken<<" max_ms="<<duration; log(line.str()); }
    while(!stopped) {
        const uint64_t elapsed=milliseconds()-start; if(elapsed>=duration) break;
        ok(LT_DTick(state.get(),elapsed));
        if(scripted && target) {
            if(elapsed>=20 && !duplicate) { sendEvent(socket.fd,*target,profile,1,1,format,counts); duplicate=true; }
            if(elapsed>=200 && !updated) {
                const std::string name="Updated-"+std::to_string(role); profile.name_length=static_cast<uint32_t>(name.size()); std::memcpy(profile.name,name.data(),name.size());
                sendEvent(socket.fd,*target,profile,4,100,format,counts); sendEvent(socket.fd,*target,profile,4,100,format,counts); updated=true;
            }
            if(elapsed>=450 && !malformed) {
                auto wire=encode(profile,format); wire.pop_back(); sendBytes(socket.fd,*target,wire,counts);
                wire=encode(profile,format);
                const std::string marker="LT3-";
                const auto found=std::search(wire.begin(),wire.end(),marker.begin(),marker.end());
                check(found!=wire.end(),"encoded identity located"); *found='?'; sendBytes(socket.fd,*target,wire,counts);
                const std::string business="1:42:"+localToken+":TEST:32:unsupported"+std::string(1,'\0');
                sendBytes(socket.fd,*target,std::vector<uint8_t>(business.begin(),business.end()),counts);
                std::vector<uint8_t> oversized(LT_D_DATAGRAM+1,'X'); sendBytes(socket.fd,*target,oversized,counts);
                malformed=true;
            }
            if(elapsed>=600 && !exited) { sendEvent(socket.fd,*target,profile,2,101,format,counts); exited=true; }
        }
        LT_DAction actions[32]={}; uint32_t count=0; ok(LT_DDrain(state.get(),actions,32,&count));
        for(uint32_t i=0;i<count;++i) {
            if(actions[i].broadcast) { ++counts.skipped_broadcast; continue; }
            sendEvent(socket.fd,actions[i].endpoint,profile,actions[i].mode,sequence++,format,counts);
        }
        fd_set ready; FD_ZERO(&ready); FD_SET(socket.fd,&ready); timeval timeout={0,10000};
        const int available=select(socket.fd+1,&ready,nullptr,nullptr,&timeout);
        if(available<0) { if(errno==EINTR)continue; throw std::runtime_error("select failed"); }
        if(available) for(unsigned batch=0;batch<32;++batch) {
            uint8_t buffer[LT_D_DATAGRAM]={}; sockaddr_in address={}; iovec io={buffer,sizeof(buffer)};
            msghdr message={}; message.msg_name=&address; message.msg_namelen=sizeof(address); message.msg_iov=&io; message.msg_iovlen=1;
            const ssize_t n=recvmsg(socket.fd,&message,0);
            if(n<0) { if(errno==EAGAIN || errno==EWOULDBLOCK)break; if(errno==EINTR)continue; throw std::runtime_error("recvmsg failed"); }
            ++counts.received;
            LT_DEndpoint actual={}; std::memcpy(actual.address,&address.sin_addr,4); actual.port=ntohs(address.sin_port);
            if(!scripted && target && (actual.port!=target->port || std::memcmp(actual.address,target->address,4)!=0)) {
                ++counts.unrelated; if(counts.unrelated<=16) log("TEST unrelated_source="+endpointText(actual)+" ignored_for_target_evidence=1"); continue;
            }
            const auto before=stats(state.get()); LT_DContact beforeContact={}; if(before.contacts) beforeContact=contact(state.get());
            LT_DEndpoint source={}; std::memcpy(source.address,&address.sin_addr,4); source.port=ntohs(address.sin_port);
            LT_DEvent event={};
            const int32_t status=(message.msg_flags&MSG_TRUNC) || message.msg_namelen!=sizeof(address) || address.sin_family!=AF_INET
                ? LT_D_INVALID : LT_DDecode(buffer,static_cast<uint32_t>(n),&source,&event);
            if(status) {
                std::ostringstream rejected; rejected<<"TEST rejected source="<<endpointText(source)<<" decode_status="<<status
                    <<" reason="<<((message.msg_flags&MSG_TRUNC)?"udp_truncated":status==LT_D_UNSUPPORTED?"unsupported_discovery_encoding_or_envelope":"invalid_discovery_frame_or_fields")<<" raw_hex=";
                for(ssize_t i=0;i<n;++i) rejected<<"0123456789abcdef"[buffer[i]>>4]<<"0123456789abcdef"[buffer[i]&15];
                if(counts.invalid+counts.unsupported<16) log(rejected.str());
                if(status==LT_D_UNSUPPORTED)++counts.unsupported; else ++counts.invalid;
                check(stats(state.get()).contacts==before.contacts,"invalid input cannot create contact");
                if(before.contacts) check(contact(state.get()).last_seen_ms==beforeContact.last_seen_ms && contact(state.get()).online==beforeContact.online,"invalid input cannot renew presence");
                continue;
            }
            const auto accepted=LT_DReceive(state.get(),&event,milliseconds()-start);
            if(!scripted && target && accepted==LT_D_OK && event.mode!=2) {
                if(!seenTarget) log("TEST target_response source="+endpointText(source)+" device="+std::string("device-")+std::string(reinterpret_cast<const char *>(event.token+4),64));
                seenTarget=true;
            }
            if(accepted!=LT_D_OK && accepted!=LT_D_IGNORED) throw std::runtime_error("state receive status "+std::to_string(accepted));
        }
        if(stats(state.get()).contacts) {
            check(!scripted || stats(state.get()).contacts==1,"duplicate packets and same names produce exactly one remote ID");
            const auto c=contact(state.get());
            seenOnline=seenOnline || c.online!=0; seenOffline=seenOffline || (seenOnline && c.online==0);
            const std::string name(reinterpret_cast<const char *>(c.profile.name),c.profile.name_length);
            seenUpdated=seenUpdated || name=="Updated-"+std::to_string(role==1?2:1);
            if(!logged || c.online!=previous.online || c.profile.name_length!=previous.profile.name_length ||
               std::memcmp(c.profile.name,previous.profile.name,c.profile.name_length)!=0) {
                std::ostringstream line; line<<"TEST pid="<<getpid()<<" peer="<<std::string(reinterpret_cast<const char *>(c.device_id),71)
                    <<" source="<<endpointText(c.profile.source)<<" online="<<c.online<<" name="<<name<<" sent="<<counts.sent<<" received="<<counts.received; log(line.str());
                previous=c; logged=true;
            }
        }
    }
    if(!scripted && target) {
        sendEvent(socket.fd,*target,profile,2,sequence++,format,counts);
    }
    { std::ostringstream line; line<<"TEST pid="<<getpid()<<" final sent="<<counts.sent<<" received="<<counts.received<<" invalid="<<counts.invalid<<" unsupported="<<counts.unsupported<<" unrelated="<<counts.unrelated<<" skipped_broadcast="<<counts.skipped_broadcast; log(line.str()); }
    if(scripted) {
        check(seenOnline && seenOffline && seenUpdated,"actual UDP online/profile/EXIT transitions");
        check(counts.invalid>=3 && counts.unsupported>=1,"truncation, bad identity, oversized and unsupported UDP packets observed");
        #ifndef LANTRANS_REAL_IDENTITY_PROBE
        const auto c=contact(state.get()); check(std::memcmp(c.profile.token,token(remoteId).data(),68)==0,"independent peer identity");
        check(target && c.profile.source.port==target->port,"recvfrom actual ephemeral peer endpoint");
#endif
        log("PASS TEST role="+std::to_string(role)+" actual UDP bidirectional discovery, duplicate/name/update/EXIT and rejection");
    } else if(!target) {
        check(!stats(state.get()).contacts && counts.sent==0 && counts.received==0,"no-peer bounded timeout");
        std::cout<<"PASS TEST no-peer deadline, zero contacts; not a 45-second lease test\n";
    }
    if(target && !scripted) {
        log("RESULT reason="+std::string(stopped?"cancelled":"deadline")+" target="+endpointText(*target)+" target_response="+(seenTarget?"1":"0"));
        if(stopped) return 130;
        if(!seenTarget) { log("TEST target deadline: no valid peer response"); return 3; }
    }
    return 0;
}
#ifndef LANTRANS_REAL_IDENTITY_PROBE
int selfTest() {
    Socket a(true),b(true);
    const pid_t first=fork(); if(first<0)throw std::runtime_error("fork first failed");
    if(first==0) { close(b.fd); b.fd=-1; try { const int result=loop(a,&b.local,1,950,true); std::_Exit(result); } catch(const std::exception &e){ std::cerr<<e.what()<<'\n'; std::_Exit(1); } }
    const pid_t second=fork();
    if(second<0) { kill(first,SIGTERM); waitpid(first,nullptr,0); throw std::runtime_error("fork second failed"); }
    if(second==0) { close(a.fd); a.fd=-1; try { const int result=loop(b,&a.local,2,950,true); std::_Exit(result); } catch(const std::exception &e){ std::cerr<<e.what()<<'\n'; std::_Exit(1); } }
    close(a.fd); a.fd=-1; close(b.fd); b.fd=-1;
    pid_t children[2]={first,second}; bool done[2]={false,false}; bool success=true;
    const auto deadline=milliseconds()+4000;
    while((!done[0] || !done[1]) && milliseconds()<deadline && !stopped) {
        for(unsigned i=0;i<2;++i) if(!done[i]) {
            int status=0; const pid_t result=waitpid(children[i],&status,WNOHANG);
            if(result==children[i]) { done[i]=true; success=success && WIFEXITED(status) && WEXITSTATUS(status)==0; }
            else if(result<0 && errno!=EINTR) { done[i]=true; success=false; }
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
    }
    for(unsigned i=0;i<2;++i) if(!done[i]) { kill(children[i],SIGKILL); waitpid(children[i],nullptr,0); success=false; }
    check(success,"both independent UDP peers exit successfully before deadline");
    Socket idle(true); loop(idle,nullptr,1,150,false);
    Socket silent(true),client(true);
    check(loop(client,&silent.local,1,150,false)==3,"explicit silent target returns bounded no-response status");
    log("PASS TEST silent directed target deadline; not a production lease proof");
    std::cout<<"PASS TEST bounded macOS UDP loopback with two independent processes; no LAN scan/broadcast\n"; return 0;
}
#endif
}
int main(int argc,char **argv) {
    std::cout.setf(std::ios::unitbuf); std::signal(SIGINT,interrupt); std::signal(SIGTERM,interrupt);
    try {
#ifndef LANTRANS_REAL_IDENTITY_PROBE
        if(argc==2 && std::string(argv[1])=="--self-test")return selfTest();
#else
        log("DEV REAL MACHINE IDENTITY: not the fixed TEST account and not a production client");
#endif
        if((argc==4 || argc==5) && std::string(argv[1])=="--target") {
            LT_DEndpoint target={};
            if(inet_pton(AF_INET,argv[2],target.address)!=1)throw std::runtime_error("invalid explicit target IPv4");
            auto number=[](const char *text,uint32_t max){std::string s=text; if(s.empty() || s.find_first_not_of("0123456789")!=std::string::npos)throw std::runtime_error("invalid numeric option"); const auto n=std::stoul(s); if(!n || n>max)throw std::runtime_error("numeric option outside bounds"); return static_cast<uint32_t>(n);};
            target.port=static_cast<uint16_t>(number(argv[3],65535)); const uint32_t duration=argc==5?number(argv[4],180000):90000;
            if(!target.address[0] || target.address[0]>=224)throw std::runtime_error("only explicit unicast IPv4 targets supported");
            Socket socket(false); return loop(socket,&target,1,duration,false);
        }
#ifdef LANTRANS_REAL_IDENTITY_PROBE
        std::cerr<<"DEV REAL IDENTITY usage: real-identity-probe --target IPv4 port [duration_ms(1..180000; default 90000)]\n";
#else
        std::cerr<<"TEST ONLY usage: discovery-probe --self-test | --target IPv4 port [duration_ms(1..180000; default 90000)]\n";
#endif
        return 2;
    } catch(const std::exception &e) { std::cerr<<"RESULT reason=error\nTEST probe error: "<<e.what()<<'\n'; return 1; }
}
