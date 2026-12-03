#ifndef LANTRANS_MAC_FILES_H
#define LANTRANS_MAC_FILES_H
#include "MacFileCommands.h"
#include <string>
namespace lt_session {struct Worker;}
#include "../../shared/engine/FileWire.h"
#include <memory>
namespace lt_files {
// Internal C++ host seam, never a public C ABI. Host and keys outlive Engine.
enum Diagnostic : uint32_t { RequestAccepted, RequestComplete, RequestAuthorized, RequestRejected, BodyStarted, TransferFailed, TransferSent, TransferSaved, RequestOuterRejected, RequestEncodingRejected, RequestRSARejected, RequestCBCRejected, RequestSignatureRejected, RequestFieldsRejected, RequestGrantRejected, DiagnosticCount };
struct Trace {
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
