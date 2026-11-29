#ifndef LANTRANS_MAC_SESSION_INTERNAL_H
#define LANTRANS_MAC_SESSION_INTERNAL_H
#include "MacSession.h"
#include "ChatDiagnostics.h"
#include <string>
namespace lt_session {
struct Options {
 std::string reportPath,displayName;
 uint64_t duration=0;bool files=false;
#ifdef LANTRANS_CHAT_TEST
 std::string testStore,testToken;
 uint16_t testBind=2425,testTarget=2425;
 bool testing=false;
#endif
};
int32_t create(const Options &,LT_MSession **);
// CLI-only counters, not protocol commands and not GUI identity controls.
enum { InputEmpty=1,InputOversize=2,InputInvalid=3,InputNotReady=4,UnknownCommand=5,StatusCommand=6,HelpCommand=7 };
int32_t note(LT_MSession *,uint64_t generation,uint32_t kind);
}
#endif
