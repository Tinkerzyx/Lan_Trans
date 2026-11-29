#include "SessionTest.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
_Static_assert(sizeof(uint64_t)==8,"generation width");
int main(int argc,char **argv){
 if(argc!=4)return 1;LT_MSession *s=NULL;uint8_t token[68];memcpy(token,"LT3-",4);memset(token+4,'a',64);
 if(LT_MSTestCreate((const uint8_t *)argv[1],(uint32_t)strlen(argv[1]),(const uint8_t *)argv[2],(uint32_t)strlen(argv[2]),token,68,(uint16_t)atoi(argv[3]),1,1000,&s))return 2;
 uint64_t generation=0,second=99;if(LT_MSConnect(s,(const uint8_t *)"127.0.0.1",9,&generation))return 3;
 if(LT_MSConnect(s,(const uint8_t *)"127.0.0.1",9,&second)!=LT_MS_BUSY||second)return 4;
 if(LT_MSTrust(s,generation+1,1)!=LT_MS_BUSY)return 5;
 uint64_t request=99;if(LT_MSFile(s,generation+1,3,1,NULL,0,&request)!=LT_MS_BUSY||request)return 10;
 if(LT_MSFile(s,generation,1,(uint64_t)0,(const uint8_t *)"relative",8,&request)!=LT_MS_ARGUMENT||request)return 11;
 if(LT_MSDisconnect(s,generation,0))return 6;
 for(unsigned i=0;i<800;++i){LT_MSEvent e;uint32_t n=0;
  if(!LT_MSPeek(s,&e,NULL,0,&n)){uint8_t bytes[512];if(n>512||LT_MSPeek(s,&e,bytes,512,&n)||LT_MSConsume(s,e.sequence))return 7;if(e.kind==LT_MS_CLOSED){if(e.exit_code!=3)return 8;LT_MSFree(s);puts("PASS true C11 session handles, copied events, repeated connect, stale trust and bounded cancellation");return 0;}}
  struct timespec wait={0,10000000};nanosleep(&wait,NULL);
 }LT_MSFree(s);return 9;
}
