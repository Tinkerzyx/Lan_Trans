#include "../../platform/macos/ChatDiagnostics.h"
#include <cstdlib>
#include <fstream>
#include <map>
#include <iostream>
void check(bool b){if(!b){std::cerr<<"FAIL diagnostic ownership/clock/count boundary\n";std::exit(1);}}
int main(int argc,char **argv){
    check(argc==2);lt_chat::ChatReport report(argv[1]);check(report.prepare());check(report.lastSuccess==lt_chat::Stage::None);
    report.success(lt_chat::Stage::Startup);report.enter(lt_chat::Stage::Storage,10);
    for(unsigned i=0;i<40;++i)report.packet(i%2?lt_chat::Outcome::V1Invalid:lt_chat::Outcome::NonTarget,20+i,10,-1,i%2!=0);
    check(report.datagrams()==40&&report.total(lt_chat::Disposition::Rejected)==20&&report.total(lt_chat::Disposition::Ignored)==20);
    report.reason="test_completed";report.exit=0;check(report.finish(100)==0);
    std::ifstream f(argv[1]);std::map<std::string,std::string> fields;std::string line;
    while(std::getline(f,line)){const auto at=line.find('=');check(at!=std::string::npos);check(fields.emplace(line.substr(0,at),line.substr(at+1)).second);}
    check(fields.at("schema_version")=="2"&&fields.at("ever_ready")=="0"&&fields.at("exit_from_stage")=="storage");
    check(fields.at("stage_startup_ms")=="10"&&fields.at("stage_storage_ms")=="90");
    check(fields.at("diagnostic_events")=="32"&&fields.at("diagnostic_events_dropped")=="10"); // storage + 40 packets + exiting
    check(fields.at("datagrams_received")=="40"&&fields.at("rejected")=="20"&&fields.at("packet.non_target_source")=="20");
    std::cout<<"PASS diagnostic fake clock stage durations, disjoint packet totals and fixed 32-event storage\n";
}
