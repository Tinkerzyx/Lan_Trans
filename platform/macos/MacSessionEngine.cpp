#include "ChatStore.h"
#include "MacFiles.h"
#include "MacSessionRuntime.h"
#include "../../shared/engine/CryptoBackend.h"
#include "ChatDiagnostics.h"
#include "MacIdentity.h"
#include "../../shared/engine/CryptoBackend.h"
#include "../../shared/engine/DiscoveryWire.h"
#include "../../shared/engine/WirePacket.h"
#include <arpa/inet.h>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <memory>
#include <string>
#include <thread>
#include <sys/socket.h>
#include <unistd.h>

namespace {
using Bytes=std::vector<uint8_t>;
using lt_chat::Outcome;
using lt_chat::Stage;
using lt_chat::ChatReport;
uint64_t clockMs(){return static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());}
struct Failure {const char *code;};
void require(bool b,const char *code){if(!b)throw Failure{code};}
struct PacketFailure {Outcome outcome;const char *code;};
uint32_t randomPacket(){
    uint32_t n=0;
    require(lt_crypto::backend::random(reinterpret_cast<uint8_t *>(&n),4),"random_failed");
    return 1+n%1000000000;
}
std::string hex(const uint8_t *p,size_t n){
    std::string out;
    for(size_t i=0;i<n;++i){out+="0123456789abcdef"[p[i]>>4];out+="0123456789abcdef"[p[i]&15];}
    return out;
}
uint32_t hexInt(const std::string &s){
    require(!s.empty()&&s.size()<=8,"public_invalid");uint32_t n=0;
    for(char c:s){if(c>='A'&&c<='F')c=static_cast<char>(c-'A'+'a');
        const auto p=std::string("0123456789abcdef").find(c);
        require(p<16,"public_invalid");n=(n<<4)|static_cast<uint32_t>(p);
    }
    return n;
}
lt_chat::Key publicKey(const std::string &body){
    const auto colon=body.find(':'),dash=body.find('-');
    require(colon!=std::string::npos&&dash!=std::string::npos&&dash>colon,"public_invalid");
    const auto caps=hexInt(body.substr(0,colon));
    require((caps&0x40100004)==0x40100004,"public_capability_unsupported");
    require(hexInt(body.substr(colon+1,dash-colon-1))==65537,"public_invalid");
    const auto text=body.substr(dash+1);require(text.size()==512,"public_invalid");
    Bytes der={0x30,0x82,1,0x0a,2,0x82,1,1,0};
    for(size_t i=0;i<text.size();i+=2)der.push_back(static_cast<uint8_t>(hexInt(text.substr(i,2))));
    der.insert(der.end(),{2,3,1,0,1});LT_CKey *key=nullptr;
    require(!LT_MacCryptoKeyImport(der.data(),static_cast<uint32_t>(der.size()),0,&key),"public_invalid");
    return lt_chat::Key(key,LT_MacCryptoKeyFree);
}
struct Socket {int fd=-1;~Socket(){if(fd>=0)close(fd);}};
struct ChatDeleter {void operator()(LT_Chat *p)const{LT_ChatFree(p);}};
Outcome chatOutcome(uint32_t why){
    switch(why){
        case LT_CHAT_RX_SOURCE:return Outcome::NonTarget;
        case LT_CHAT_RX_LIMIT:return Outcome::ChatLimit;
        case LT_CHAT_RX_AUTH_FAILURE:return Outcome::ChatAuth;
        case LT_CHAT_RX_SEMANTIC:return Outcome::ChatSemantic;
        case LT_CHAT_RX_IDENTITY:return Outcome::ChatIdentity;
        case LT_CHAT_RX_TEXT:return Outcome::ChatText;
        case LT_CHAT_RX_CONFLICT:return Outcome::ChatConflict;
        case LT_CHAT_RX_RECEIPT_INVALID:return Outcome::ReceiptInvalid;
        case LT_CHAT_RX_RECEIPT_UNKNOWN_OR_LATE:return Outcome::ReceiptUnknown;
        case LT_CHAT_RX_MESSAGE:return Outcome::ChatReceived;
        case LT_CHAT_RX_DUPLICATE:return Outcome::ChatDuplicate;
        case LT_CHAT_RX_RECEIPT:return Outcome::ReceiptAccepted;
        default:return Outcome::ChatInternal;
    }
}
void execute(lt_session::Worker &host,ChatReport &report,uint64_t start){
    auto elapsed=[&](){return clockMs()-start;};
    const auto &options=host.options;
    sockaddr_in destination={};destination.sin_family=AF_INET;destination.sin_port=htons(2425);
    require(inet_pton(AF_INET,host.target.c_str(),&destination.sin_addr)==1,"input_ipv4_invalid");
    const auto first=ntohl(destination.sin_addr.s_addr)>>24;require(first&&first<224,"input_ipv4_invalid");
    const auto duration=options.duration;
    std::string local,storePath;uint16_t bindPort=2425;
#ifdef LANTRANS_CHAT_TEST
    if(options.testing){require(first==127,"test_arguments_invalid");local=options.testToken;storePath=options.testStore;bindPort=options.testBind;destination.sin_port=htons(options.testTarget);}
    else
#endif
    {uint8_t token[68];uint32_t n=0;require(!LT_MacIdentityRead(token,68,&n),"identity_failed");
     local.assign(reinterpret_cast<char *>(token),68);storePath=lt_chat::productionStorePath();}
    report.success(Stage::Startup);report.enter(Stage::Storage,elapsed());host.sync(report);
    lt_chat::Store store(storePath);uint8_t modulus[256];
    require(lt_crypto::backend::keyInfo(store.ownKey.get(),modulus),"storage_public_export_failed");
    const auto ownAnswer=std::string(options.files?"41d00004:10001-":"40500004:10001-")+hex(modulus,256);
    const uint32_t discoveryFlags=options.files?0x03e40000:0x03c00000;
    report.success(Stage::Storage);
    if(host.stop.load()){report.reason=host.stop.load()==1?"quit_before_ready":host.stop.load()==3?"input_closed":"cancelled";report.exit=host.stop.load()==1?3:130;return;}
    report.enter(Stage::Socket,elapsed());host.sync(report);
    Socket socket;socket.fd=::socket(AF_INET,SOCK_DGRAM,0);
    require(socket.fd>=0,"socket_create_failed");int socketBuffer=131072;
    require(!setsockopt(socket.fd,SOL_SOCKET,SO_SNDBUF,&socketBuffer,sizeof(socketBuffer))&&
        !setsockopt(socket.fd,SOL_SOCKET,SO_RCVBUF,&socketBuffer,sizeof(socketBuffer)),"socket_buffer_failed");
    sockaddr_in bindAddress={};bindAddress.sin_family=AF_INET;bindAddress.sin_port=htons(bindPort);
#ifdef LANTRANS_CHAT_TEST
    if(options.testing)bindAddress.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
#endif
    require(!bind(socket.fd,reinterpret_cast<sockaddr *>(&bindAddress),sizeof(bindAddress)),"socket_bind_failed");
    LT_DEndpoint endpoint={};std::memcpy(endpoint.address,&destination.sin_addr,4);endpoint.port=ntohs(destination.sin_port);
    report.success(Stage::Socket);report.enter(Stage::Discovery,elapsed());host.sync(report);
    auto send=[&](const uint8_t *p,size_t n){
        if(sendto(socket.fd,p,n,0,reinterpret_cast<sockaddr *>(&destination),sizeof(destination))!=static_cast<ssize_t>(n)){
            ++report.sendErrors;++report.errors;report.event(elapsed(),"system","send_failed");
            require(report.sendErrors+report.receiveErrors<20,"socket_io_limit");
        }
    };
    uint32_t control=randomPacket();
    auto v1=[&](uint32_t command,const std::string &body){
        require(control<=INT32_MAX,"control_packet_exhausted");
        const auto text="1:"+std::to_string(control++)+":"+local+":LanTrans-Mac:"+std::to_string(command)+":"+body;
        Bytes b(text.begin(),text.end());b.push_back(0);send(b.data(),b.size());
    };
    uint64_t nextDiscovery=0,nextRequest=0,lastAnswer=0,lastDiscoveryAnswer=0,rateWindow=0;
    uint32_t ratePackets=0;
    std::string peer;uint32_t peerOptions=0,peerCrypto=0;
    lt_chat::Key offered(nullptr,LT_MacCryptoKeyFree),trusted(nullptr,LT_MacCryptoKeyFree);
    std::unique_ptr<LT_Chat,ChatDeleter> chat;
    std::unique_ptr<lt_files::Engine> files;
    bool asking=false,stop=false;
    auto snapshot=[&](){if(chat)require(!LT_ChatStatus(chat.get(),&report.stats),"chat_status_failed");host.sync(report);};
    auto ready=[&](){
        LT_Chat *raw=nullptr;
        require(!LT_ChatCreate(reinterpret_cast<const uint8_t *>(local.data()),static_cast<uint32_t>(local.size()),
            reinterpret_cast<const uint8_t *>(peer.data()),static_cast<uint32_t>(peer.size()),
            reinterpret_cast<const uint8_t *>("LanTrans-Mac"),12,&endpoint,store.ownKey.get(),trusted.get(),
            randomPacket(),elapsed(),&raw),"chat_create_failed");
        chat.reset(raw);asking=false;report.trusted=1;
        report.success(Stage::AwaitTrust);report.enter(Stage::Ready,elapsed());report.success(Stage::Ready);
        if(options.files)files=std::make_unique<lt_files::Engine>(host,local,peer,store.ownKey.get(),trusted.get(),destination.sin_addr.s_addr,ntohs(destination.sin_port),bindPort,socket.fd,(peerOptions&0x240000)==0x240000&&(peerCrypto&0x1800000)==0x1800000);
        host.sync(report);require(host.emit(LT_MS_READY,nullptr,0,0,0,files&&files->supported()?1:(options.files&&(peerOptions&0x240000)==0x240000&&(peerCrypto&0x1800000)==0x1800000?-2:0)),"event_queue_limit");
    };
    auto processChat=[&](const uint8_t *p,uint32_t n,uint64_t now){
        if(!chat)return Outcome::ChatNotReady;
        uint32_t why=LT_CHAT_RX_INTERNAL;
        LT_ChatReceiveEx(chat.get(),p,n,&endpoint,now,&why);snapshot();return chatOutcome(why);
    };
    auto processPacket=[&](const uint8_t *p,uint32_t n,uint64_t now,int32_t &plainMode)->Outcome{
        if(n>=4&&!std::memcmp(p,"IP2:",4)){if(files&&files->receive(p,n,now))return Outcome::ChatReceived;return processChat(p,n,now);}
        LT_WirePacket wire={};if(LT_WireParseV1(p,n,&wire))return Outcome::V1Invalid;
        const auto mode=wire.command&255;plainMode=static_cast<int32_t>(mode);
        if(mode>=1&&mode<=4){
            LT_DEvent discovery={};const auto code=LT_DDecode(p,n,&endpoint,&discovery);
            if(code)return code==LT_D_UNSUPPORTED?Outcome::DiscoveryUnsupported:Outcome::DiscoveryInvalid;
            const std::string identity(reinterpret_cast<char *>(discovery.token),68);
            if(!peer.empty()&&peer!=identity)return Outcome::IdentityChanged;
            if(mode==2||mode==4)return Outcome::DiscoveryBackground;
            if((discovery.options&0x02400000)!=0x02400000)return Outcome::CapabilityUnsupported;
            const bool duplicate=report.discovered!=0;
            peer=identity;peerOptions=discovery.options;report.discovered=1;
            {std::lock_guard<std::mutex> lock(host.mutex);std::memcpy(host.peer,discovery.token,68);host.nameLength=discovery.name_length;std::memcpy(host.name,discovery.name,discovery.name_length);}
            require(host.emit(LT_MS_PEER),"event_queue_limit");
            if(!duplicate){report.success(Stage::Discovery);report.enter(Stage::KeyExchange,now);host.sync(report);}
            if(mode==1&&(!lastDiscoveryAnswer||now>=lastDiscoveryAnswer+500)){
                v1(3|discoveryFlags,options.displayName);lastDiscoveryAnswer=now?now:1;
            }
            return duplicate?Outcome::DiscoveryDuplicate:Outcome::DiscoveryAccepted;
        }
        if(peer.empty()||wire.user.length!=68)return Outcome::IdentityMissing;
        if(std::memcmp(p+wire.user.offset,peer.data(),68))return Outcome::IdentityChanged;
        if(mode==0x21)return processChat(p,n,now);
        if(mode==0x72){
            if(lastAnswer&&now<lastAnswer+500)return Outcome::ControlLimited;
            v1(0x73,ownAnswer);lastAnswer=now?now:1;return Outcome::PublicRequest;
        }
        if(mode!=0x73)return Outcome::UnsupportedMode;
        lt_chat::Key candidate(nullptr,LT_MacCryptoKeyFree);
        try{const std::string answer(reinterpret_cast<const char *>(p+wire.body.offset),wire.body.length);candidate=publicKey(answer);peerCrypto=hexInt(answer.substr(0,answer.find(':')));}
        catch(const Failure &f){return !std::strcmp(f.code,"public_capability_unsupported")?Outcome::PublicCapability:Outcome::PublicInvalid;}
        const auto der=lt_chat::exportPublic(candidate.get());
        if(chat||asking){
            if(der!=lt_chat::exportPublic(chat?trusted.get():offered.get()))throw PacketFailure{Outcome::PinnedConflict,"pinned_key_conflict"};
            return Outcome::PublicDuplicate;
        }
        try{
            report.exchanged=1;const auto known=store.check(peer,der);offered=std::move(candidate);
            report.success(Stage::KeyExchange);report.enter(Stage::AwaitTrust,now);host.sync(report);
            if(known){trusted=std::move(offered);ready();}
            else {asking=true;const auto fp=lt_chat::fingerprint(der);host.sync(report);
                require(host.emit(LT_MS_TRUST,reinterpret_cast<const uint8_t *>(fp.data()),static_cast<uint32_t>(fp.size())),"event_queue_limit");}
        }catch(const lt_chat::StoreError &e){
            throw PacketFailure{!std::strcmp(e.code,"pinned_key_conflict")?Outcome::PinnedConflict:Outcome::TrustStorage,e.code};
        }
        return Outcome::PublicReply;
    };
    auto command=[&](lt_session::Command &c){
        using C=lt_session::Command;
        if(c.kind>=C::FileOffer){if(files)files->command(c,elapsed());else host.fileEvent(c.request,7,1,0,0,nullptr,0,7);return;}
        if(c.kind==C::Note){switch(c.note){
            case lt_session::InputEmpty:++report.inputEmpty;break;
            case lt_session::InputOversize:++report.inputOversize;report.event(elapsed(),"input","line_too_long");break;
            case lt_session::InputInvalid:++report.inputInvalid;report.event(elapsed(),"input","invalid_text");break;
            case lt_session::InputNotReady:++report.inputNotReady;break;
            case lt_session::UnknownCommand:++report.unknownCommand;break;
            case lt_session::StatusCommand:++report.statusRequests;break;
            case lt_session::HelpCommand:++report.helpRequests;break;
        }return;}
        if(c.kind==C::Accept||c.kind==C::Reject){
            if(!asking)return;
            if(c.kind==C::Reject){report.reason="trust_declined";report.exit=130;stop=true;return;}
            store.accept(peer,lt_chat::exportPublic(offered.get()));trusted=std::move(offered);ready();return;
        }
        uint32_t id=0;int32_t status=LT_C_ARGUMENT;
        if(chat)status=LT_ChatSend(chat.get(),c.bytes.data(),static_cast<uint32_t>(c.bytes.size()),elapsed(),&id);
        if(status){++report.inputSendRejected;report.event(elapsed(),"input","send_rejected");require(host.emit(LT_MS_SEND_REJECTED,nullptr,0,0,c.request,status),"event_queue_limit");}
        else require(host.emit(LT_MS_SENT,c.bytes.data(),static_cast<uint32_t>(c.bytes.size()),id,c.request),"event_queue_limit");
        snapshot();
    };
    while(!host.stop.load()&&!stop){
        const auto now=elapsed();
        if(files)files->tick(now);
        if(duration&&now>=duration){report.reason="deadline";report.exit=chat?0:3;break;}
        if(!report.discovered&&now>=nextDiscovery){v1(1|discoveryFlags,options.displayName);nextDiscovery=now+1000;}
        if(report.discovered&&!chat&&!asking&&!offered&&now>=nextRequest){v1(0x72,options.files?"41d00004":"40500004");nextRequest=now+2000;}
        if(chat){
            require(!LT_ChatTick(chat.get(),now),"chat_tick_failed");snapshot();LT_ChatEvent event={};uint32_t n=0;
            while(!LT_ChatPeek(chat.get(),&event,nullptr,0,&n)){
                Bytes bytes(n);require(!LT_ChatPeek(chat.get(),&event,bytes.data(),n,&n),"chat_event_failed");
                if(event.kind==LT_CHAT_SEND)send(bytes.data(),bytes.size());
                else if(event.kind==LT_CHAT_INCOMING)require(host.emit(LT_MS_RECEIVED,bytes.data(),n,event.packet),"event_queue_limit");
                else if(event.kind==LT_CHAT_PENDING_EVENT){}
                else if(event.kind==LT_CHAT_DELIVERED)require(host.emit(LT_MS_DELIVERED,nullptr,0,event.packet),"event_queue_limit");
                else if(event.kind==LT_CHAT_FAILED){report.event(now,"session","receipt_timeout");require(host.emit(LT_MS_FAILED,nullptr,0,event.packet),"event_queue_limit");}
                require(!LT_ChatConsume(chat.get()),"chat_consume_failed");
                if(!bytes.empty())lt_crypto::wipe(bytes.data(),static_cast<uint32_t>(bytes.size()));
            }
        }
        lt_session::Command c(lt_session::Command::Note);
        while(host.take(c)){command(c);if(stop||host.stop.load())break;}
        if(stop||host.stop.load())break;
        snapshot();
        fd_set readers;FD_ZERO(&readers);FD_SET(socket.fd,&readers);
        timeval wait={0,files&&files->busy()?1000:50000};const auto selected=select(socket.fd+1,&readers,nullptr,nullptr,&wait);
        if(selected<0){if(errno==EINTR)continue;throw Failure{"socket_select_failed"};}
        if(!FD_ISSET(socket.fd,&readers))continue;
        uint8_t bytes[60001];sockaddr_in source={};iovec io={bytes,sizeof(bytes)};msghdr message={};
        message.msg_name=&source;message.msg_namelen=sizeof(source);message.msg_iov=&io;message.msg_iovlen=1;
        const auto length=recvmsg(socket.fd,&message,MSG_DONTWAIT);
        if(length<0){
            if(errno==EAGAIN||errno==EINTR)continue;
            ++report.receiveErrors;++report.errors;report.event(elapsed(),"system","receive_failed");
            require(report.sendErrors+report.receiveErrors<20,"socket_io_limit");continue;
        }
        const auto receivedAt=elapsed();
        const bool target=source.sin_family==AF_INET&&source.sin_port==destination.sin_port&&source.sin_addr.s_addr==destination.sin_addr.s_addr;
        Outcome outcome=Outcome::NonTarget;int32_t mode=-1;
        if(receivedAt-rateWindow>=1000){rateWindow=receivedAt;ratePackets=0;}
        if(++ratePackets>200){outcome=Outcome::RateLimited;std::this_thread::sleep_for(std::chrono::milliseconds(5));}
        else if(!target)outcome=Outcome::NonTarget;
        else if(message.msg_flags&MSG_TRUNC)outcome=Outcome::Truncated;
        else if(length>60000)outcome=Outcome::Oversize;
        else if(!length)outcome=Outcome::Empty;
        else {
            try{outcome=processPacket(bytes,static_cast<uint32_t>(length),receivedAt,mode);}
            catch(const PacketFailure &e){report.packet(e.outcome,receivedAt,static_cast<uint32_t>(length),mode,target);throw Failure{e.code};}
            catch(...){report.packet(Outcome::ChatInternal,receivedAt,static_cast<uint32_t>(length),mode,target);throw;}
        }
        report.packet(outcome,receivedAt,static_cast<uint32_t>(length),mode,target);
    }
    // Preserve already submitted CLI diagnostics/rejection on a following quit,
    // but never accept trust or send queued text after disconnect/cancel.
    lt_session::Command remaining(lt_session::Command::Note);
    while(host.take(remaining))if(remaining.kind==lt_session::Command::Note||remaining.kind==lt_session::Command::Reject)command(remaining);
    snapshot();
    if(host.stop.load()&&!stop){const auto why=host.stop.load();report.reason=why==1?(chat?"quit":"quit_before_ready"):why==3?"input_closed":"cancelled";report.exit=why==1?(chat?0:3):130;}
}
}
namespace lt_session {
void run(Worker &host,lt_chat::ChatReport &report,uint64_t start){
    try{execute(host,report,start);}
    catch(const lt_chat::StoreError &e){++report.errors;report.reason="storage_failed";report.errorCode=e.code;report.event(clockMs()-start,"error",e.code);}
    catch(const Failure &e){++report.errors;report.reason=e.code;report.errorCode=e.code;report.event(clockMs()-start,"error",e.code);}
    catch(...){++report.errors;report.reason="internal_error";report.errorCode="internal_error";report.event(clockMs()-start,"error","internal_error");}
}
}
