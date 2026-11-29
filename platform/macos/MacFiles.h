#ifndef LANTRANS_MAC_FILES_H
#define LANTRANS_MAC_FILES_H
#include "MacSessionRuntime.h"
#include "../../shared/engine/FileWire.h"
#include <memory>
namespace lt_files {
struct Engine {
 struct State;struct Runner;std::unique_ptr<State> state;std::unique_ptr<Runner> runner;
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
