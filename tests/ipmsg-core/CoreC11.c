#include "LanTransIPCore.h"
#include <assert.h>
#include <stddef.h>
#include <string.h>
_Static_assert(sizeof(LT_ICPeerFileCapabilities)==48,"capabilities snapshot ABI");
_Static_assert(offsetof(LT_ICPeerFileCapabilities,revision)==32,"capability revision offset");
_Static_assert(sizeof(LT_ICPresence)==616,"presence snapshot ABI");
_Static_assert(offsetof(LT_ICPresence,peer)==36,"presence identity offset");
_Static_assert(sizeof(LT_ICReceiveStats)==24,"traffic snapshot ABI");
_Static_assert(sizeof(LT_ICState)==24,"state snapshot ABI");
_Static_assert(offsetof(LT_ICState,generation)==16,"state generation offset");
_Static_assert(sizeof(LT_ICPeerOffer)==160,"peer snapshot fixed ABI");
_Static_assert(offsetof(LT_ICPeerOffer,ticket)==8,"peer ticket alignment");
_Static_assert(offsetof(LT_ICPeerOffer,peer)==24,"peer identity offset");
_Static_assert(sizeof(LT_ICEvent2)==64,"versioned event ABI");
_Static_assert(offsetof(LT_ICEvent2,generation)==8,"V2 field offset");
_Static_assert(sizeof(LT_ICEvent)==32,"fixed ABI layout");
_Static_assert(offsetof(LT_ICEvent,kind)==16,"fixed ABI offset");
int main(void) {
    LT_IPCore *core=NULL;
    assert(LT_ICCreate(NULL)==LT_IC_ARGUMENT);
    assert(LT_ICCreate(&core)==LT_IC_OK && core);
    LT_ICState state={0};
    assert(LT_ICGetState(core,&state)==LT_IC_OK && state.struct_size==24 && state.state==LT_IC_STATE_NEW);
    uint32_t pending=99,configured=99;
    assert(LT_ICPeerCounts(core,&pending,&configured)==LT_IC_NOT_READY && !pending && !configured);
    assert(LT_ICStart(core)==LT_IC_NOT_READY);
    assert(!LT_ICGetState(core,&state) && state.state==LT_IC_STATE_NEW && state.last_start_error==LT_IC_NOT_READY && !state.bound_port);
    LT_ICEvent event={0}; uint32_t length=0;
    uint8_t output[64]; memset(output,0x5a,sizeof(output));
    assert(LT_ICRead(core,&event,output,1,&length)==LT_IC_BUFFER);
    assert(length==17 && event.kind==0 && output[0]==0x5a);
    assert(LT_ICRead(core,&event,output,sizeof(output),&length)==LT_IC_OK);
    assert(event.kind==LT_IC_BLOCKED && length==17 && !memcmp(output,"network_not_ready",17));
    assert(LT_ICPop(core,event.generation)==LT_IC_OK);
    assert(LT_ICRead(core,&event,output,sizeof(output),&length)==LT_IC_EMPTY && length==0 && event.kind==0);
    assert(LT_ICPop(core,1)==LT_IC_EMPTY);
    assert(LT_ICStop(core)==LT_IC_OK);
    assert(LT_ICPop(core,1)==LT_IC_NOT_READY);
    assert(LT_ICRead(core,&event,output,sizeof(output),&length)==LT_IC_OK && event.kind==LT_IC_STOPPED && event.generation==2);
    assert(LT_ICPop(core,2)==LT_IC_OK);
    assert(LT_ICStart(core)==LT_IC_NOT_READY);
    LT_ICFree(core); LT_ICFree(NULL);
    return 0;
}

_Static_assert(sizeof(LT_ICFileContext)==48,"file context ABI");
_Static_assert(offsetof(LT_ICFileContext,context)==40,"file context offset");

_Static_assert(sizeof(LT_ICDirectoryHeader)==288,"directory header ABI");
_Static_assert(offsetof(LT_ICDirectoryHeader,name)==32,"directory header name offset");
