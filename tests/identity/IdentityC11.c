#include "../../platform/macos/MacIdentity.h"
#include <stdio.h>
#include <string.h>
int main(void) {
    uint8_t out[69]; uint32_t n=999;
    memset(out,0xcc,sizeof(out));
    if(LT_MacIdentityRead(out,67,&n)!=LT_MI_BUFFER || n!=68)return 1;
    for(unsigned i=0;i<67;++i)if(out[i])return 2;
    if(out[67]!=0xcc)return 3;
    if(LT_MacIdentityRead(out,68,&n)!=LT_MI_OK || n!=68 || memcmp(out,"LT3-",4) || out[68]!=0xcc)return 4;
    for(unsigned i=4;i<68;++i)if(!((out[i]>='0' && out[i]<='9') || (out[i]>='a' && out[i]<='f')))return 5;
    puts("PASS C11 machine identity ABI: capacity, no terminator, format valid (value withheld)");
    return 0;
}
