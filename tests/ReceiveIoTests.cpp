#include <windows.h>
#include "../core/ReceiveIo.h"
#include <thread>
#include <atomic>
#include <iostream>
#include <stdexcept>
static void check(bool v,const char *s){if(!v)throw std::runtime_error(s);}
static uint64_t field(const std::string &xml,const char *name){auto key=std::string(name)+"=\"";auto at=xml.rfind(key);check(at!=std::string::npos,"missing numeric field");return std::stoull(xml.substr(at+key.size()));}
int main(){try{
 for(int phase=1;phase<=9;++phase){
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
 check(io->firstBody()&&!io->firstBody(),"body diagnostic flooding");io->received(888);io->progress(888);io->finish(true);
 auto xml=lt_transfer::SnapshotXml();check(xml.find("io_calls=\"10000\"")!=std::string::npos,"aggregated fast calls lost");
 check(xml.find("io_inflight=\"0\"")!=std::string::npos,"terminal remained active");
 auto gap=lt_transfer::NewReceiveIo(921,922,0x62,0,1000);gap->received(100);
 {lt_transfer::IoScope scope(gap,lt_transfer::IoMetadataTime);Sleep(1200);}
 gap->received(200);gap->received(200); // Header bytes do not change body done.
 gap->received(201);gap->finish(true);xml=lt_transfer::SnapshotXml();
 check(xml.find("io_gap_start_done=\"100\"")!=std::string::npos&&xml.find("io_gap_end_done=\"200\"")!=std::string::npos,"recv gap body boundaries overwritten by later reads");
 check(xml.find("io_gap_phase=\"8\"")!=std::string::npos,"metadata recv gap stage");
 auto outside=lt_transfer::NewReceiveIo(931,932,0x62,0,1000);outside->received(0);Sleep(1100);outside->received(0);outside->finish(false);
 xml=lt_transfer::SnapshotXml();check(field(xml,"io_gap_uncovered_ms")>=1000,"uncovered processing gap not retained");
 auto failed=lt_transfer::NewReceiveIo(941,942,0x62,0,1000);LARGE_INTEGER size{};
 check(!lt_transfer::IoCall(failed,lt_transfer::IoMetadataSize,[&]{return GetFileSizeEx(INVALID_HANDLE_VALUE,&size);}),"metadata failure fixture");
 check(GetLastError()==ERROR_INVALID_HANDLE,"metadata last error changed");failed->finish(false);xml=lt_transfer::SnapshotXml();
 check(field(xml,"io_result")==0&&field(xml,"io_os_error")==ERROR_INVALID_HANDLE,"numeric metadata result/error missing");
 check(field(xml,"io_error_count")==1&&field(xml,"io_last_error_phase")==7,"aggregated metadata failure missing");
 std::cout<<"PASS all9 live IO stages; max recv gap survives later reads with body boundaries, metadata/uncovered attribution, numeric result/error; 10000 fast calls aggregated\n";return 0;
 }catch(const std::exception &e){std::cerr<<e.what()<<'\n';return 1;}}
