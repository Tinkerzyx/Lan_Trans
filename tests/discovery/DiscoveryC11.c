#include "../../shared/engine/DiscoveryWire.h"
#include <stdio.h>
#include <string.h>
_Static_assert(sizeof(uint64_t)==8,"64-bit clock");
int main(void) {
    uint8_t local[68];
    LT_Discovery *state=NULL;
    LT_DEvent event={0}, decoded={0};
    LT_DContact contact={0};
    LT_DStats stats={0};
    LT_DAction action={0};
    uint8_t wire[1024]; uint32_t size=0, count=0;
    memset(local,'0',sizeof(local)); memcpy(local,"LT3-",4); local[67]='1';
    if(LT_DCreate(local,68,0,&state))return 1;
    memcpy(event.token,local,68); event.token[67]='2'; event.mode=1;
    event.name[0]='N'; event.name_length=1; event.host[0]='H'; event.host_length=1;
    event.source.address[0]=127; event.source.address[3]=1; event.source.port=30000;
    if(LT_DEncode(&event,LT_D_IPDICT,wire,sizeof(wire),&size))return 2;
    if(LT_DDecode(wire,size,&event.source,&decoded))return 3;
    if(LT_DReceive(state,&decoded,0) || LT_DGet(state,0,&contact) || !contact.online)return 4;
    if(memcmp(contact.device_id,"device-",7) || LT_DDrain(state,&action,1,&count) || count!=1 || action.mode!=3)return 5;
    if(LT_DTick(state,45000) || LT_DGet(state,0,&contact) || contact.online)return 6;
    if(LT_DStatus(state,&stats) || stats.contacts!=1)return 7;
    LT_DFree(state); LT_DFree(NULL);
    puts("PASS C11 discovery ABI: owned state, copied events/snapshots/actions and explicit 45000ms clock");
    return 0;
}
