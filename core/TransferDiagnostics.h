#pragma once
#include <array>
#include <mutex>
#include <sstream>
#include <stdint.h>

// Local numeric metadata only. No endpoint, identity, path, name or key bytes.
namespace lt_transfer {
enum Stage { Offered=1, CacheRead, Authenticated, Prepared, Selected, RequestBuilt,
    Connecting, Connected, RequestSent, BodyStarted, Complete, Cancelled,
    PeerClosed, SocketFailure, DiskFailure, Timeout, Rejected, KeyReply,
    KeyReplyRejected, CacheUpdated, SourceChanged, Sending, Stopped, KeyQuery,
    ReceiveIoSlow, ReceiveIoSummary };
struct Event {
    uint64_t sequence=0,elapsed=0,done=0,total=0;
    uint32_t category=0,direction=0,offer=0,packet=0,command=0,suite=0;
    uint32_t host_status=0,advertised_status=0,key_capa=0,authenticated_ec=0,selected_capa=0;
    uint32_t before=0,after=0,error=0;
    uint64_t io_phase=0,io_active_ms=0,io_max_ms=0,io_max_phase=0,io_recv_idle_ms=0;
    uint64_t io_calls=0,io_slow_calls=0,io_wait_ms=0,io_recv_ms=0,io_open_ms=0;
    uint64_t io_write_ms=0,io_flush_ms=0,io_close_ms=0,io_inflight=0;
    uint64_t io_recv_count=0,io_first_recv_ms=0,io_gap_max_ms=0,io_gap_start_tick=0,io_gap_end_tick=0;
    uint64_t io_gap_start_done=0,io_gap_end_done=0,io_gap_phase=0,io_gap_phase_ms=0,io_gap_mask=0,io_gap_uncovered_ms=0;
    uint64_t io_metadata_ms=0,io_process_ms=0,io_result=3,io_os_error=0;
    uint64_t io_error_count=0,io_last_error_phase=0,io_last_os_error=0;
};
struct Ring {
    std::mutex mutex;std::array<Event,128> rows{};size_t start=0,count=0;
    uint64_t sequence=0,dropped=0;
};
inline Ring &ring(){static Ring value;return value;}
inline void Append(Event e) {
    auto &r=ring();std::lock_guard<std::mutex> lock(r.mutex);
    e.elapsed=GetTickCount64();if(r.sequence!=UINT64_MAX)++r.sequence;e.sequence=r.sequence;
    if(r.count==r.rows.size()){r.start=(r.start+1)%r.rows.size();--r.count;if(r.dropped!=UINT64_MAX)++r.dropped;}
    r.rows[(r.start+r.count)%r.rows.size()]=e;++r.count;
}
inline void Record(Stage stage,uint32_t offer=0,uint32_t packet=0,uint32_t command=0,
    uint32_t suite=0,uint32_t host=0,uint32_t key=0,uint32_t ec=0,uint32_t selected=0,
    uint32_t before=0,uint32_t after=0,uint32_t error=0,uint64_t done=0,uint64_t total=0,uint32_t direction=0,uint32_t advertised=0) noexcept {
    try {
        Event e;e.category=stage;e.offer=offer;e.packet=packet;e.command=command;e.suite=suite;
        e.host_status=host;e.advertised_status=advertised;e.key_capa=key;e.authenticated_ec=ec;e.selected_capa=selected;
        e.before=before;e.after=after;e.error=error;e.done=done;e.total=total;e.direction=direction;
        Append(e);
    }catch(...){/* Diagnostic failure never changes a transfer. */}
}
inline void PollReceiveIo() noexcept;
inline std::string SnapshotXml() noexcept {
    try {PollReceiveIo();std::array<Event,128> rows{};size_t count;uint64_t dropped;
        {auto &r=ring();std::lock_guard<std::mutex> lock(r.mutex);count=r.count;dropped=r.dropped;
            for(size_t i=0;i<count;i++)rows[i]=r.rows[(r.start+i)%r.rows.size()];}
        std::ostringstream out;out<<"<transferDiagnostics dropped=\""<<dropped<<"\">";
        for(size_t i=0;i<count;i++){const auto &e=rows[i];out<<"<trace";
#define LT_TRACE_FIELD(name) out<<" " #name "=\""<<e.name<<"\""
            LT_TRACE_FIELD(sequence);LT_TRACE_FIELD(elapsed);LT_TRACE_FIELD(category);LT_TRACE_FIELD(direction);
            LT_TRACE_FIELD(offer);LT_TRACE_FIELD(packet);LT_TRACE_FIELD(command);LT_TRACE_FIELD(suite);
            LT_TRACE_FIELD(host_status);LT_TRACE_FIELD(advertised_status);LT_TRACE_FIELD(key_capa);LT_TRACE_FIELD(authenticated_ec);LT_TRACE_FIELD(selected_capa);
            LT_TRACE_FIELD(before);LT_TRACE_FIELD(after);LT_TRACE_FIELD(error);LT_TRACE_FIELD(done);LT_TRACE_FIELD(total);
            if(e.category==ReceiveIoSlow||e.category==ReceiveIoSummary){
                LT_TRACE_FIELD(io_phase);LT_TRACE_FIELD(io_active_ms);LT_TRACE_FIELD(io_max_ms);LT_TRACE_FIELD(io_max_phase);
                LT_TRACE_FIELD(io_recv_idle_ms);LT_TRACE_FIELD(io_calls);LT_TRACE_FIELD(io_slow_calls);
                LT_TRACE_FIELD(io_wait_ms);LT_TRACE_FIELD(io_recv_ms);LT_TRACE_FIELD(io_open_ms);LT_TRACE_FIELD(io_write_ms);
                LT_TRACE_FIELD(io_flush_ms);LT_TRACE_FIELD(io_close_ms);LT_TRACE_FIELD(io_inflight);
                LT_TRACE_FIELD(io_recv_count);LT_TRACE_FIELD(io_first_recv_ms);LT_TRACE_FIELD(io_gap_max_ms);
                LT_TRACE_FIELD(io_gap_start_tick);LT_TRACE_FIELD(io_gap_end_tick);LT_TRACE_FIELD(io_gap_start_done);LT_TRACE_FIELD(io_gap_end_done);
                LT_TRACE_FIELD(io_gap_phase);LT_TRACE_FIELD(io_gap_phase_ms);LT_TRACE_FIELD(io_gap_mask);LT_TRACE_FIELD(io_gap_uncovered_ms);
                LT_TRACE_FIELD(io_metadata_ms);LT_TRACE_FIELD(io_process_ms);LT_TRACE_FIELD(io_result);LT_TRACE_FIELD(io_os_error);
                LT_TRACE_FIELD(io_error_count);LT_TRACE_FIELD(io_last_error_phase);LT_TRACE_FIELD(io_last_os_error);
            }
#undef LT_TRACE_FIELD
            out<<"/>";}
        out<<"</transferDiagnostics>";return out.str();
    }catch(...){return "";}
}
}
#include "ReceiveIo.h"
