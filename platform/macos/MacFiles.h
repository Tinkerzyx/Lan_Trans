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
struct Host {
 virtual ~Host()=default;
 virtual void diagnostic(uint32_t) {}
 virtual bool stopping() const=0;
 virtual void fail()=0;
 virtual uint64_t generation() const=0;
 virtual uint64_t nextTransfer()=0;
 virtual bool loopbackOnly() const=0;
 virtual bool sendOfferDatagram(int fd,const uint8_t *p,uint32_t n,uint32_t address,uint16_t port,uint64_t,uint32_t){return sendDatagram(fd,p,n,address,port);}
 virtual bool sendDatagram(int,const uint8_t *,uint32_t,uint32_t,uint16_t)=0;
 virtual bool fileEvent(uint64_t,uint32_t,uint32_t,uint64_t,uint64_t,const uint8_t *,uint32_t,int32_t,uint32_t=0)=0;
};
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
