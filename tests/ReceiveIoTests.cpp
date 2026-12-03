#include <windows.h>
#include "../core/ReceiveIo.h"
#include <thread>
#include <atomic>
#include <iostream>
#include <stdexcept>
static void check(bool v,const char *s){if(!v)throw std::runtime_error(s);}
int main(){try{
 for(int phase=1;phase<=6;++phase){
  auto io=lt_transfer::NewReceiveIo(901,902,0xc00862,0x41900004,777);
  io->progress(123);std::atomic<bool> entered{false};
  std::thread worker([&]{lt_transfer::IoScope scope(io,lt_transfer::IoPhase(phase));entered=true;Sleep(1600);});
  while(!entered)Sleep(1);Sleep(1100);
  auto live=lt_transfer::SnapshotXml();
  bool observed=live.find("io_phase=\""+std::to_string(phase)+"\"")!=std::string::npos&&live.find("io_inflight=\"1\"")!=std::string::npos;
  worker.join();check(observed,"blocked call not observable before returning");
  io->finish(false);auto xml=lt_transfer::SnapshotXml();
  check(xml.find("io_max_phase=\""+std::to_string(phase)+"\"")!=std::string::npos,"terminal max stage");
 }
 auto io=lt_transfer::NewReceiveIo(911,912,0x62,0,888);
 for(int i=0;i<10000;++i){lt_transfer::IoScope scope(io,lt_transfer::IoWrite);SetLastError(1234);}
 check(GetLastError()==1234,"instrumentation changed last error");
 check(io->firstBody()&&!io->firstBody(),"body diagnostic flooding");io->received();io->progress(888);io->finish(true);
 auto xml=lt_transfer::SnapshotXml();check(xml.find("io_calls=\"10000\"")!=std::string::npos,"aggregated fast calls lost");
 check(xml.find("io_inflight=\"0\"")!=std::string::npos,"terminal remained active");
 std::cout<<"PASS active unreturned recv/open/write/flush/close and network wait observation; terminal maxima, 10000 fast calls aggregated, error preservation\n";return 0;
 }catch(const std::exception &e){std::cerr<<e.what()<<'\n';return 1;}}
