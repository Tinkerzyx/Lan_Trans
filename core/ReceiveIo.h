#pragma once
#include "TransferDiagnostics.h"
#include <memory>
#include <vector>
#include <algorithm>
#ifdef LANTRANS_RECEIVE_IO_TEST
#include <cstdlib>
#include <atomic>
#endif

namespace lt_transfer {
// Local numeric diagnostics only. Never holds a lock across a socket/disk call.
// Snapshot polling can observe an operation which has not returned yet.
enum IoPhase { IoIdle=0, IoWait=1, IoRecv=2, IoOpen=3, IoWrite=4, IoFlush=5, IoClose=6 };
class ReceiveIo {
    std::mutex mutex_;
    Event state_;
    uint64_t started_=0,lastRecv_=0,lastReport_=0;
    bool ended_=false,bodyReported_=false;
    uint64_t maxima_[7]={};
    Event sample(uint64_t now,Stage category) {
        Event e=state_;e.category=category;
        e.io_active_ms=started_?now-started_:0;e.io_inflight=started_?1:0;
        e.io_recv_idle_ms=now-lastRecv_;
        e.io_wait_ms=maxima_[IoWait];e.io_recv_ms=maxima_[IoRecv];e.io_open_ms=maxima_[IoOpen];
        e.io_write_ms=maxima_[IoWrite];e.io_flush_ms=maxima_[IoFlush];e.io_close_ms=maxima_[IoClose];
        return e;
    }
public:
    ReceiveIo(uint32_t offer,uint32_t packet,uint32_t command,uint32_t suite,uint64_t total) {
        state_.offer=offer;state_.packet=packet;state_.command=command;state_.suite=suite;state_.total=total;
        lastRecv_=GetTickCount64();
    }
    void progress(uint64_t done) noexcept {try{std::lock_guard<std::mutex> lock(mutex_);state_.done=done;}catch(...){}}
    void begin(IoPhase phase) noexcept {try{std::lock_guard<std::mutex> lock(mutex_);state_.io_phase=phase;started_=GetTickCount64();}catch(...){}}
    void end() noexcept {try{
        std::lock_guard<std::mutex> lock(mutex_);uint64_t now=GetTickCount64(),ms=started_?now-started_:0;
        auto phase=state_.io_phase;if(phase>6)return;
        ++state_.io_calls;maxima_[phase]=(std::max)(maxima_[phase],ms);
        if(ms>state_.io_max_ms){state_.io_max_ms=ms;state_.io_max_phase=phase;}
        if(ms>=1000)++state_.io_slow_calls;
        if(ms>=1000&&now-lastReport_>=1000){auto e=sample(now,ReceiveIoSlow);e.io_inflight=0;Append(e);lastReport_=now;}
        started_=0;state_.io_phase=IoIdle;
    }catch(...){}}
    void received() noexcept {try{std::lock_guard<std::mutex> lock(mutex_);lastRecv_=GetTickCount64();}catch(...){}}
    bool firstBody() noexcept {try{std::lock_guard<std::mutex> lock(mutex_);if(bodyReported_)return false;bodyReported_=true;return true;}catch(...){return false;}}
    bool poll() noexcept {try{
        std::lock_guard<std::mutex> lock(mutex_);uint64_t now=GetTickCount64();
        if(ended_)return false;
        if(!ended_&&started_&&now-started_>=1000&&now-lastReport_>=1000){Append(sample(now,ReceiveIoSlow));lastReport_=now;}
        return true;
    }catch(...){return true;}}
    void finish(bool success) noexcept {try{
        std::lock_guard<std::mutex> lock(mutex_);if(ended_)return;ended_=true;
        auto e=sample(GetTickCount64(),ReceiveIoSummary);e.error=success?0:1;Append(e);
    }catch(...){}}
};
struct ReceiveRegistry {std::mutex mutex;std::vector<std::weak_ptr<ReceiveIo>> rows;};
inline ReceiveRegistry &receiveRegistry(){static ReceiveRegistry value;return value;}
inline std::shared_ptr<ReceiveIo> NewReceiveIo(uint32_t offer,uint32_t packet,uint32_t command,uint32_t suite,uint64_t total) noexcept {
    try{auto io=std::make_shared<ReceiveIo>(offer,packet,command,suite,total);auto &r=receiveRegistry();
        std::lock_guard<std::mutex> lock(r.mutex);
        r.rows.erase(std::remove_if(r.rows.begin(),r.rows.end(),[](const std::weak_ptr<ReceiveIo> &v){return v.expired();}),r.rows.end());
        r.rows.push_back(io);return io;
    }catch(...){return {};}
}
inline void PollReceiveIo() noexcept {try{auto &r=receiveRegistry();std::lock_guard<std::mutex> lock(r.mutex);
    for(auto it=r.rows.begin();it!=r.rows.end();){auto io=it->lock();if(!io||!io->poll())it=r.rows.erase(it);else ++it;}
}catch(...){}}
class IoScope {
    std::shared_ptr<ReceiveIo> io_;
public:
    IoScope(const std::shared_ptr<ReceiveIo> &io,IoPhase phase):io_(io){
        DWORD error=GetLastError();if(io_)io_->begin(phase);SetLastError(error);
#ifdef LANTRANS_RECEIVE_IO_TEST
        // Isolated test DLL only. No production runtime override or identity.
        static std::atomic<bool> used{false};char p[16]={},delay[16]={};
        if(GetEnvironmentVariableA("LT_TEST_IO_PHASE",p,sizeof(p))&&atoi(p)==phase&&
            !used.exchange(true)&&GetEnvironmentVariableA("LT_TEST_IO_DELAY_MS",delay,sizeof(delay)))
            Sleep((std::min)(30000,atoi(delay)));
#endif
    }
    ~IoScope(){DWORD error=GetLastError();if(io_)io_->end();SetLastError(error);}
    IoScope(const IoScope&)=delete;
};
template<class F> auto IoCall(const std::shared_ptr<ReceiveIo> &io,IoPhase phase,F function)->decltype(function()) {
    IoScope scope(io,phase);return function();
}
}
