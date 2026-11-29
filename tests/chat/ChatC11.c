#include "../../shared/engine/Chat.h"
#include "../../platform/macos/MacCrypto.h"
#include <string.h>
#include <stdio.h>
_Static_assert(sizeof(uint64_t)==8,"clock width");
int main(void){
 uint8_t local[68],peer[68];memcpy(local,"LT3-",4);memset(local+4,'a',64);memcpy(peer,"LT3-",4);memset(peer+4,'b',64);
 LT_CKey *own=NULL,*remote=NULL;LT_Chat *chat=NULL;LT_DEndpoint ep={{127,0,0,1},2425};uint32_t packet=0,n=0;LT_ChatEvent event={0};LT_ChatStats stats={0};
 if(LT_MacCryptoKeyGenerate(&own)||LT_MacCryptoKeyGenerate(&remote))return 1;
 if(LT_ChatCreate(local,68,peer,68,(const uint8_t *)"host",4,&ep,own,remote,42,0,&chat))return 2;
 if(LT_ChatSend(chat,(const uint8_t *)"hello",5,0,&packet)||packet!=42)return 3;
 if(LT_ChatPeek(chat,&event,NULL,0,&n)||event.kind!=LT_CHAT_SEND||n<100)return 4;
 if(LT_ChatStatus(chat,&stats)||stats.events!=2||stats.pending!=1||stats.clock_ms)return 5;
 if(LT_ChatConsume(chat)||LT_ChatTick(chat,10000)||LT_ChatStatus(chat,&stats)||stats.timeouts!=1)return 6;
 uint32_t outcome=0;const uint8_t bad[]={1,2,3};
 if(LT_ChatReceiveEx(chat,bad,3,&ep,10000,&outcome)!=LT_C_FORMAT||outcome!=LT_CHAT_RX_RECEIPT_INVALID)return 7;
 if(LT_ChatReceive(chat,bad,3,&ep,10000)!=LT_C_FORMAT)return 8;
 LT_ChatFree(chat);LT_MacCryptoKeyFree(own);LT_MacCryptoKeyFree(remote);
 puts("PASS true C11 chat ABI and explicit event ownership/clock");return 0;
}
