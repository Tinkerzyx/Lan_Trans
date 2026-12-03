#include "platform/macos/ipmsg-core/FileHostBridge.h"
#include <cassert>
#include <chrono>
#include <thread>
#include <iostream>
#include <future>
using namespace lt_files;
int main(){
 DrainProgress drain;drain.enqueued=1000;assert(!drain.observe(800));assert(!drain.observe(800));assert(drain.observe(750));
 drain.enqueued+=100;assert(!drain.observe(850));assert(drain.observe(800));
 drain.known=false;assert(!drain.observe(700));assert(drain.observe(600));assert(!drain.observe(1200));

 SendStats stats;stats.tick(120,500);stats.selected(0,false);stats.selected(1,true);stats.sent(100,500,0);stats.tick(3,400);stats.sent(-1,400,EAGAIN);stats.sent(-1,400,EINTR);stats.sent(-1,400,EIO);stats.sent(400,400,0);
 assert(stats.send_calls==5&&stats.send_positive==2&&stats.send_short==1&&stats.send_again==1&&stats.send_intr==1&&stats.send_errors==1);
 assert(stats.select_calls==2&&stats.select_zero==1&&stats.select_writable==1&&stats.select_unwritable==1&&stats.pending_max==500&&stats.stall_tick_max_ms==120&&stats.stall_tick_current_ms==0);

 lt_files::CoreFileHost traceHost(19);lt_files::Trace trace{};trace.category=lt_files::RequestOuterRejected;
 for(uint64_t i=0;i<200;i++){trace.transfer=i;traceHost.trace(trace);}
 uint64_t lost=0;assert(traceHost.takeTrace(trace,lost)&&trace.transfer==72&&lost==72);unsigned kept=1;
 while(traceHost.takeTrace(trace,lost))++kept;assert(kept==128&&!traceHost.stopping());
 Trace stalled{};stalled.category=203;stalled.idle_ms=10001;stalled.pending_bytes=123;stalled.output_offset=2590;stalled.output_payload=12833;stalled.socket_writable=0;stalled.io_flags=5;
 traceHost.trace(stalled);assert(traceHost.takeTrace(trace,lost)&&trace.category==203&&trace.idle_ms==10001&&trace.pending_bytes==123&&trace.output_offset==2590&&trace.output_payload==12833&&trace.socket_writable==0&&trace.io_flags==5);
 traceHost.cancel();traceHost.trace(trace);assert(traceHost.takeTrace(trace,lost)); // stop/join tail remains inspectable

 bool invalid=false;try{CoreFileHost bad(0);}catch(const std::invalid_argument&){invalid=true;}assert(invalid);
 CoreFileHost diagnostics(10);
 diagnostics.diagnostic(RequestAccepted);diagnostics.diagnostic(RequestAccepted);diagnostics.diagnostic(DiagnosticCount);diagnostics.diagnostic(UINT32_MAX);
 auto recorded=diagnostics.takeDiagnostics();assert(recorded[RequestAccepted]==2);for(unsigned i=1;i<DiagnosticCount;i++)assert(recorded[i]==0);
 for(auto count:diagnostics.takeDiagnostics())assert(count==0);
 diagnostics.cancel();diagnostics.diagnostic(RequestAccepted);for(auto count:diagnostics.takeDiagnostics())assert(count==0);
 CoreFileHost bounded(11);const uint8_t name[]="copy";
 for(uint64_t i=1;i<=128;i++)assert(bounded.fileEvent(i,3,1,100,5,name,4,0,1));
 assert(!bounded.fileEvent(129,3,1,100,5,name,4,0,1)&&bounded.stopping());
 CoreFileEvent e{};for(uint64_t i=1;i<=128;i++){assert(bounded.take(e));assert(e.id==i&&e.generation==11&&e.name.size()==4);}assert(!bounded.take(e));
 CoreFileHost cancelled(12);cancelled.cancel();assert(!cancelled.fileEvent(1,1,1,0,0,nullptr,0,0,0));
 CoreFileHost host(42);assert(host.nextTransfer()==1&&host.nextTransfer()==2);
 {
  // No TCP/UDP capability, no key/store or file read. Exercise actual reused runner.
  Engine engine(host,"unused","unused",nullptr,nullptr,0,0,0,-1,false);
  assert(!engine.supported());engine.tick(100);
  lt_session::Command c(lt_session::Command::FileOffer);c.request=77;c.bytes={'/','u','n','u','s','e','d'};engine.command(c,100);
  auto end=std::chrono::steady_clock::now()+std::chrono::seconds(3);bool received=false;
  while(std::chrono::steady_clock::now()<end){if(host.take(e)){received=true;break;}std::this_thread::sleep_for(std::chrono::milliseconds(1));}
  assert(received&&e.generation==42&&e.id==77&&e.state==7&&e.error==7&&e.direction==1);
  host.cancel();
 } // join precedes host destruction; no callbacks after this barrier.
 assert(!host.fileEvent(78,1,1,0,0,nullptr,0,0,0));
 CoreFileHost wires(44);uint8_t wire[]={1,2,3};assert(wires.sendDatagram(-1,wire,3,0x0100007f,2425));wire[0]=9;CoreFileDatagram copied{};assert(wires.takeDatagram(copied)&&copied.bytes[0]==1&&copied.port==2425);
 for(unsigned i=0;i<64;i++)assert(wires.sendDatagram(-1,wire,3,0x0100007f,2425));assert(!wires.sendDatagram(-1,wire,3,0x0100007f,2425)&&wires.stopping()&&!wires.takeDatagram(copied));
 // Terminal lifecycle revokes invitations but never the independent ACK/control wire.
 for(uint32_t terminal: {3u,4u,5u,6u,7u,8u}){
  CoreFileHost lifecycle(45);assert(lifecycle.fileEvent(10,1,1,3,0,nullptr,0,0,0));
  assert(lifecycle.sendOfferDatagram(-1,wire,3,0x0100007f,2425,10,100));CoreFileDatagram held{};assert(lifecycle.takeDatagram(held));
  assert(lifecycle.sendOfferDatagram(-1,wire,3,0x0100007f,2425,10,100)&&lifecycle.sendDatagram(-1,wire,3,0x0100007f,2425));
  assert(lifecycle.fileEvent(99,7,1,0,0,nullptr,0,8,0)&&lifecycle.outboundCurrent(held.transfer,held.offer,held.epoch));
  assert(lifecycle.fileEvent(10,terminal,1,3,0,nullptr,0,0,0));bool invoked=false;
  assert(!lifecycle.outboundCurrent(held.transfer,held.offer,held.epoch)&&!lifecycle.sendCurrent(held.transfer,held.offer,held.epoch,[&]{invoked=true;})&&!invoked);
  CoreFileDatagram ack{};assert(lifecycle.takeDatagram(ack)&&ack.epoch==0&&!lifecycle.takeDatagram(ack));
  assert(lifecycle.fileEvent(10,1,1,3,0,nullptr,0,0,0)&&lifecycle.sendOfferDatagram(-1,wire,3,0x0100007f,2425,10,101));
  assert(!lifecycle.outboundCurrent(held.transfer,held.offer,held.epoch)); // even reused caller transfer ID cannot revive old epoch
 }
 CoreFileHost barrier(46);assert(barrier.fileEvent(1,1,1,3,0,nullptr,0,0,0)&&barrier.sendOfferDatagram(-1,wire,3,0x0100007f,2425,1,7));CoreFileDatagram leased{};assert(barrier.takeDatagram(leased));
 std::promise<void> inside,release,terminalStarted,terminalDone;auto permission=release.get_future();auto done=terminalDone.get_future();
 std::thread sender([&]{assert(barrier.sendCurrent(leased.transfer,leased.offer,leased.epoch,[&]{inside.set_value();permission.wait();}));});inside.get_future().wait();
 std::thread terminal([&]{terminalStarted.set_value();assert(barrier.fileEvent(1,6,1,3,0,nullptr,0,0,0));terminalDone.set_value();});terminalStarted.get_future().wait();
 assert(done.wait_for(std::chrono::milliseconds(20))==std::future_status::timeout);release.set_value();sender.join();terminal.join();assert(!barrier.outboundCurrent(leased.transfer,leased.offer,leased.epoch));
 // Unknown directory totals preserve actual done; ordinary file validation stays strict.
 CoreFileHost unknown(47);assert(unknown.fileEvent(1,3,0,0,123,nullptr,0,0,2));assert(unknown.take(e)&&e.total==0&&e.done==123);
 CoreFileHost mismatch(48);assert(mismatch.fileEvent(1,7,0,10,11,nullptr,0,19,2));assert(mismatch.take(e)&&e.error==19);
 CoreFileHost invalidProgress(49);assert(!invalidProgress.fileEvent(1,3,0,10,11,nullptr,0,0,1));
 CoreFileHost capacity(43);
 {Engine engine(capacity,"unused","unused",nullptr,nullptr,0,0,0,-1,false);
  for(unsigned i=0;i<65;i++){lt_session::Command c(lt_session::Command::FileCancel);c.request=i+1;engine.command(c,0);}
  assert(capacity.stopping());}
 std::cout<<"PASS B5A existing file runner against core host: fixed generation/copied bounded events, disabled capability fails before disk/network, cancellation/join and command admission; no Session worker linked\n";
}
