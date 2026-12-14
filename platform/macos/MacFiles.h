#ifndef LANTRANS_MAC_FILES_H
#define LANTRANS_MAC_FILES_H
#include "MacFileCommands.h"
#include <string>
namespace lt_session {struct Worker;}
#include "../../shared/engine/FileWire.h"
#include <memory>
#include <algorithm>
#include <cerrno>
namespace lt_files {
// Internal C++ host seam, never a public C ABI. Host and keys outlive Engine.
enum Diagnostic : uint32_t { RequestAccepted, RequestComplete, RequestAuthorized, RequestRejected, BodyStarted, TransferFailed, TransferSent, TransferSaved, RequestOuterRejected, RequestEncodingRejected, RequestRSARejected, RequestCBCRejected, RequestSignatureRejected, RequestFieldsRejected, RequestGrantRejected, DiagnosticCount };
// Per-attempt aggregate only: no packet contents or per-tick log flooding.
struct DrainProgress {
 uint64_t enqueued=0,drained=0;bool known=false;
 bool observe(uint64_t queued){
  if(queued>enqueued){known=false;return false;}
  uint64_t value=enqueued-queued;
  if(!known){drained=value;known=true;return false;}
  if(value<=drained)return false;
  drained=value;return true;
 }
};
struct SendStats {
 uint64_t select_calls=0,select_zero=0,select_writable=0,select_unwritable=0,select_errors=0;
 uint64_t send_calls=0,send_positive=0,send_short=0,send_again=0,send_intr=0,send_errors=0;
 uint64_t drain_updates=0,send_idle_max_ms=0;
 uint64_t stall_tick_max_ms=0,stall_tick_current_ms=0,pending_max=0;
 void tick(uint64_t gap,uint64_t pending){if(pending){pending_max=std::max(pending_max,pending);stall_tick_current_ms=std::max(stall_tick_current_ms,gap);stall_tick_max_ms=std::max(stall_tick_max_ms,stall_tick_current_ms);}}
 void selected(int result,bool writable){++select_calls;if(result<0)++select_errors;else if(!result)++select_zero;if(result>=0){if(writable)++select_writable;else ++select_unwritable;}}
 void sent(int64_t n,uint64_t requested,int code){++send_calls;if(n>0){++send_positive;if(uint64_t(n)<requested)++send_short;stall_tick_current_ms=0;}else if(n<0&&(code==EAGAIN||code==EWOULDBLOCK))++send_again;else if(n<0&&code==EINTR)++send_intr;else ++send_errors;}
};
struct Trace {
 SendStats sender;
 uint64_t tcp_info_known=0,tcp_send_window=0,tcp_send_buffer=0,tcp_retransmit_bytes=0,tcp_rto_ms=0;
 uint64_t generation=0,transfer=0,elapsed=0,done=0,total=0;
 uint32_t offer=0,packet=0,command=0,suite=0,category=0,direction=0,format=0;int32_t error=0;
 // Category 203: numeric snapshot before timeout/connection teardown, not wire data.
 uint64_t idle_ms=0,tick_gap_ms=0,pending_bytes=0,output_offset=0,output_payload=0,producer_ms=0;
 uint32_t producer_status=0,socket_writable=2,io_flags=0; // writable 2 = unavailable

};
struct Host {
 virtual ~Host()=default;
 virtual void diagnostic(uint32_t) {}
 virtual void trace(const Trace &) {}
 virtual bool stopping() const=0;
 virtual void fail()=0;
 virtual uint64_t generation() const=0;
 virtual uint64_t nextTransfer()=0;
 virtual bool loopbackOnly() const=0;
 virtual bool sendOfferDatagram(int fd,const uint8_t *p,uint32_t n,uint32_t address,uint16_t port,uint64_t,uint32_t){return sendDatagram(fd,p,n,address,port);}
 virtual bool sendDatagram(int,const uint8_t *,uint32_t,uint32_t,uint16_t)=0;
 virtual bool fileEvent(uint64_t,uint32_t,uint32_t,uint64_t,uint64_t,const uint8_t *,uint32_t,int32_t,uint32_t=0)=0;
};
#ifdef LANTRANS_IPCORE_TESTING
// Offline public TEST vectors enter the exact production parser.
int testRequest(const uint8_t *,uint32_t,const LT_CKey *,const LT_CKey *,const std::string &,uint32_t &,LT_FRequest *,Trace * = nullptr);
#endif
struct Engine {
 std::unique_ptr<Host> ownedHost;
 struct State;struct Runner;std::unique_ptr<State> state;std::unique_ptr<Runner> runner;
 // -2 is receive-only: no listener is created or borrowed.
 // Borrowed listener must be exclusive to this engine and outlive it; -1 uses legacy owned listener.
 Engine(Host &,const std::string &,const std::string &,const LT_CKey *,const LT_CKey *,uint32_t,uint16_t,uint16_t,int,bool,int borrowedListener=-1);
private:
 Engine(std::unique_ptr<Host>,const std::string &,const std::string &,const LT_CKey *,const LT_CKey *,uint32_t,uint16_t,uint16_t,int,bool);
public:
 Engine(lt_session::Worker &,const std::string &local,const std::string &peer,const LT_CKey *own,const LT_CKey *trusted,uint32_t address,uint16_t port,uint16_t localPort,int udp,bool supported);
 ~Engine();
 bool receive(const uint8_t *,uint32_t,uint64_t);
 void command(const lt_session::Command &,uint64_t);
 void tick(uint64_t);
 bool busy()const;
 bool supported()const;
};
}
#endif
