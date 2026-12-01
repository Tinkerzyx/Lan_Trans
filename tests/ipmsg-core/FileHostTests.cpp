#include "platform/macos/ipmsg-core/FileHostBridge.h"
#include <cassert>
#include <chrono>
#include <thread>
#include <iostream>
using namespace lt_files;
int main(){
 bool invalid=false;try{CoreFileHost bad(0);}catch(const std::invalid_argument&){invalid=true;}assert(invalid);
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
 CoreFileHost capacity(43);
 {Engine engine(capacity,"unused","unused",nullptr,nullptr,0,0,0,-1,false);
  for(unsigned i=0;i<65;i++){lt_session::Command c(lt_session::Command::FileCancel);c.request=i+1;engine.command(c,0);}
  assert(capacity.stopping());}
 std::cout<<"PASS B5A existing file runner against core host: fixed generation/copied bounded events, disabled capability fails before disk/network, cancellation/join and command admission; no Session worker linked\n";
}
