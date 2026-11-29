#ifndef LANTRANS_CHAT_DIAGNOSTICS_H
#define LANTRANS_CHAT_DIAGNOSTICS_H
#include "../../shared/engine/Chat.h"
#include <array>
#include <fstream>
#include <iostream>
#include <string>

namespace lt_chat {
enum class Stage { Startup, Storage, Socket, Discovery, KeyExchange, AwaitTrust, Ready, Exiting, Count, None=255 };
inline const char *stageName(Stage s) {
    if(s==Stage::None)return "none";
    static constexpr const char *names[]={"startup","storage","socket","discovery","key_exchange","await_trust","ready","exiting"};
    return names[static_cast<size_t>(s)];
}
enum class Disposition { Accepted, Ignored, Rejected };
// Each recvmsg result belongs to exactly one packet outcome. System/input/stage
// events are recorded separately and never added to this table a second time.
#define LT_CHAT_PACKET_OUTCOMES(X) \
 X(NonTarget,non_target_source,Ignored) \
 X(Truncated,truncated,Rejected) X(Oversize,oversize,Rejected) X(Empty,empty_datagram,Rejected) \
 X(RateLimited,receive_rate_limited,Ignored) X(V1Invalid,v1_invalid,Rejected) \
 X(DiscoveryUnsupported,discovery_unsupported,Rejected) X(DiscoveryInvalid,discovery_invalid,Rejected) \
 X(DiscoveryBackground,discovery_background,Ignored) X(DiscoveryDuplicate,discovery_duplicate,Ignored) \
 X(DiscoveryAccepted,discovery_accepted,Accepted) \
 X(IdentityMissing,identity_missing,Rejected) X(IdentityChanged,identity_changed,Rejected) \
 X(CapabilityUnsupported,capability_unsupported,Rejected) \
 X(PublicRequest,public_request,Accepted) X(PublicReply,public_reply,Accepted) \
 X(PublicDuplicate,public_duplicate,Ignored) X(ControlLimited,control_rate_limited,Ignored) \
 X(PublicInvalid,public_invalid,Rejected) X(PublicCapability,public_capability_unsupported,Rejected) \
 X(PinnedConflict,pinned_key_conflict,Rejected) X(TrustStorage,trust_storage_error,Rejected) \
 X(ChatNotReady,chat_not_ready,Rejected) X(ChatReceived,chat_received,Accepted) \
 X(ChatDuplicate,chat_duplicate,Accepted) X(ReceiptAccepted,receipt_accepted,Accepted) \
 X(ReceiptInvalid,receipt_invalid,Rejected) X(ReceiptUnknown,receipt_unknown_or_late,Rejected) \
 X(ChatAuth,chat_authentication_failed,Rejected) X(ChatSemantic,chat_semantic_unsupported,Rejected) \
 X(ChatIdentity,chat_identity_mismatch,Rejected) X(ChatText,chat_text_invalid,Rejected) \
 X(ChatConflict,chat_conflict,Rejected) X(ChatLimit,chat_resource_limit,Rejected) \
 X(ChatInternal,chat_internal_error,Rejected) X(UnsupportedMode,unsupported_mode,Rejected)
enum class Outcome {
#define LT_ENUM(name,label,disposition) name,
    LT_CHAT_PACKET_OUTCOMES(LT_ENUM)
#undef LT_ENUM
    Count
};
inline const char *outcomeName(Outcome o) {
    static constexpr const char *names[]={
#define LT_NAME(name,label,disposition) #label,
        LT_CHAT_PACKET_OUTCOMES(LT_NAME)
#undef LT_NAME
    };
    return names[static_cast<size_t>(o)];
}
inline Disposition disposition(Outcome o) {
    static constexpr Disposition values[]={
#define LT_DISP(name,label,disposition) Disposition::disposition,
        LT_CHAT_PACKET_OUTCOMES(LT_DISP)
#undef LT_DISP
    };
    return values[static_cast<size_t>(o)];
}
#undef LT_CHAT_PACKET_OUTCOMES

struct DiagnosticEvent {
    uint64_t elapsed=0;
    Stage stage=Stage::Startup;
    const char *kind="stage",*reason="startup";
    uint32_t length=0,selected=0;
    int32_t mode=-1; // Only unencrypted v1 header modes; never decrypted data.
};
class ChatReport {
    std::string path_;
    std::array<uint64_t,static_cast<size_t>(Stage::Count)> durations_{};
    std::array<uint64_t,static_cast<size_t>(Outcome::Count)> packets_{};
    std::array<DiagnosticEvent,32> events_{};
    uint32_t eventCount_=0;
    uint64_t entered_=0,lastNow_=0,dropped_=0;
    bool finished_=false,finalizing_=false;
public:
    Stage current=Stage::Startup,lastSuccess=Stage::None,exitFrom=Stage::Startup;
    bool everReady=false;
    const char *reason="startup_error",*errorCode="none";
    uint32_t discovered=0,exchanged=0,trusted=0,errors=0;
    uint64_t inputEmpty=0,inputOversize=0,inputInvalid=0,inputNotReady=0,inputSendRejected=0,
        unknownCommand=0,statusRequests=0,helpRequests=0,sendErrors=0,receiveErrors=0;
    int exit=1;
    LT_ChatStats stats={};
    explicit ChatReport(std::string path):path_(std::move(path)) {}
    ~ChatReport() noexcept { if(!finished_){try{write(lastNow_);}catch(...){}} }
    bool prepare() noexcept { return write(0); }
    void event(uint64_t now,const char *kind,const char *why,uint32_t length=0,int32_t mode=-1,bool selected=false) noexcept {
        if(now<lastNow_)now=lastNow_;
        lastNow_=now;
        if(eventCount_==events_.size()){++dropped_;return;}
        events_[eventCount_++]={now,current,kind,why,length,selected?1u:0u,mode};
    }
    void enter(Stage next,uint64_t now) noexcept {
        if(next==current)return;
        durations_[static_cast<size_t>(current)]+=now-entered_;
        current=next;entered_=now;lastNow_=now;
        if(next==Stage::Ready)everReady=true;
        event(now,"stage",stageName(next));
    }
    void success(Stage stage) noexcept {
        if(lastSuccess==Stage::None||static_cast<size_t>(stage)>static_cast<size_t>(lastSuccess))lastSuccess=stage;
    }
    void packet(Outcome o,uint64_t now,uint32_t length,int32_t mode,bool selected) noexcept {
        ++packets_[static_cast<size_t>(o)];
        event(now,"packet",outcomeName(o),length,mode,selected);
    }
    uint64_t total(Disposition d) const noexcept {
        uint64_t n=0;
        for(size_t i=0;i<packets_.size();++i)if(disposition(static_cast<Outcome>(i))==d)n+=packets_[i];
        return n;
    }
    uint64_t outcomeCount(Outcome o) const noexcept {return packets_[static_cast<size_t>(o)];}
    uint64_t datagrams() const noexcept {
        return total(Disposition::Accepted)+total(Disposition::Ignored)+total(Disposition::Rejected);
    }
    void status() const {
        std::cout<<"STATUS stage="<<stageName(current)<<" last_success="<<stageName(lastSuccess)
            <<" received="<<stats.received<<" delivered="<<stats.delivered<<" pending="<<stats.pending
            <<" timeouts="<<stats.timeouts<<" datagrams="<<datagrams()
            <<" ignored="<<total(Disposition::Ignored)<<" rejected="<<total(Disposition::Rejected)<<std::endl;
        for(size_t i=0;i<packets_.size();++i)if(packets_[i])
            std::cout<<"STATUS_REASON "<<outcomeName(static_cast<Outcome>(i))<<"="<<packets_[i]<<std::endl;
    }
    bool write(uint64_t now) noexcept {
        try {
            std::ofstream f(path_,std::ios::out|std::ios::trunc);
            if(!f)return false;
            f<<"schema_version=2\nreason="<<reason<<"\nexit="<<exit<<"\nerror_code="<<errorCode
                <<"\ncurrent_stage="<<stageName(current)<<"\nlast_success_stage="<<stageName(lastSuccess)
                <<"\nexit_from_stage="<<stageName(exitFrom)<<"\never_ready="<<everReady
                <<"\nelapsed_ms="<<now<<"\ndiscovery="<<discovered<<"\nkey_exchange="<<exchanged<<"\ntrust="<<trusted
                <<"\nverified_incoming="<<stats.received<<"\ncorrect_receipts="<<stats.delivered
                <<"\nduplicates="<<stats.duplicates<<"\nrejected="<<total(Disposition::Rejected)
                <<"\nconflicts="<<stats.conflicts<<"\ntimeouts="<<stats.timeouts<<"\npending="<<stats.pending
                <<"\nerrors="<<errors<<"\nsend_errors="<<sendErrors<<"\nreceive_errors="<<receiveErrors
                <<"\nchat_api_rejected="<<stats.rejected<<"\ndatagrams_received="<<datagrams()
                <<"\ndatagrams_accepted="<<total(Disposition::Accepted)<<"\ndatagrams_ignored="<<total(Disposition::Ignored)
                <<"\ndatagrams_rejected="<<total(Disposition::Rejected)<<"\nwindows_ui=not_observed\n";
            for(size_t i=0;i<durations_.size();++i)
                f<<"stage_"<<stageName(static_cast<Stage>(i))<<"_ms="<<durations_[i]+(i==static_cast<size_t>(current)?now-entered_:0)<<'\n';
            for(size_t i=0;i<packets_.size();++i)f<<"packet."<<outcomeName(static_cast<Outcome>(i))<<'='<<packets_[i]<<'\n';
            f<<"input_empty="<<inputEmpty<<"\ninput_oversize="<<inputOversize<<"\ninput_invalid="<<inputInvalid
                <<"\ninput_not_ready="<<inputNotReady<<"\ninput_send_rejected="<<inputSendRejected
                <<"\nunknown_command="<<unknownCommand<<"\nstatus_requests="<<statusRequests<<"\nhelp_requests="<<helpRequests
                <<"\ndiagnostic_events="<<eventCount_<<"\ndiagnostic_events_dropped="<<dropped_<<'\n';
            for(uint32_t i=0;i<eventCount_;++i){const auto &e=events_[i];
                f<<"event."<<i<<'='<<e.elapsed<<','<<stageName(e.stage)<<','<<e.kind<<','<<e.reason<<','<<e.length<<','<<e.mode<<','<<e.selected<<'\n';
            }
            f<<"report_complete="<<(finalizing_?1:0)<<'\n';
            f.flush();if(!f)return false;f.close();return !f.fail();
        } catch(...) { return false; }
    }
    int finish(uint64_t now,bool quiet=false) noexcept {
        exitFrom=current;enter(Stage::Exiting,now);lastNow_=now;finalizing_=true;
        if(!write(now)) {
            reason="report_write_failed";errorCode="report_write_failed";exit=1;++errors;finalizing_=false;
            if(!quiet)std::cerr<<"CHAT DEV REPORT_WRITE_FAILED：报告保存失败，不能判定成功。"<<std::endl;
            // Best effort only; no exception from cleanup, no invented success.
            write(now);finished_=true;return 1;
        }
        finished_=true;return exit;
    }
};
}
#endif
