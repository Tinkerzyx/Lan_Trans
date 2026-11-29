/* Public synthetic keys only; no user keys. */
#ifdef _MSC_VER
#define _CRT_SECURE_NO_WARNINGS
#endif
#include "../../platform/macos/MacCrypto.h"
#include <stdio.h>
#include <string.h>
static unsigned digit(char c){return c>='0'&&c<='9'?(unsigned)(c-'0'):(unsigned)(c-'a'+10);}
int main(int argc,char **argv){
    uint8_t priv[4096],pub[4096];uint32_t pn=0,un=0;char line[10000];
    if(argc!=2)return 1;FILE *f=fopen(argv[1],"r");if(!f)return 2;
    while(fgets(line,sizeof(line),f)){
        char *hex=strchr(line,' ');if(!hex)continue;*hex++=0;
        uint8_t *out=NULL;uint32_t *n=NULL;
        if(!strcmp(line,"sender.private_der")){out=priv;n=&pn;}
        if(!strcmp(line,"sender.public_der")){out=pub;n=&un;}
        if(!out)continue;size_t size=strcspn(hex,"\r\n");if(size%2||size/2>4096){fclose(f);return 3;}
        *n=(uint32_t)(size/2);for(uint32_t i=0;i<*n;++i)out[i]=(uint8_t)(digit(hex[i*2])*16+digit(hex[i*2+1]));
    }fclose(f);
    LT_CKey *private_key=NULL,*public_key=NULL;if(LT_MacCryptoKeyImport(priv,pn,1,&private_key)||LT_MacCryptoKeyImport(pub,un,0,&public_key))return 4;
    const uint8_t frame[]="IP2:0::Z";uint8_t envelope[4096],plain[4096],covered[4096];uint32_t n=0,p=0,c=0;
    if(LT_CSeal(private_key,public_key,frame,sizeof(frame)-1,NULL,0,&n)||n>sizeof(envelope))return 5;
    if(LT_CSeal(private_key,public_key,frame,sizeof(frame)-1,envelope,sizeof(envelope),&n))return 6;
    if(LT_COpen(private_key,public_key,envelope,n,plain,sizeof(plain),&p)||LT_CVerify(public_key,plain,p,covered,sizeof(covered),&c))return 7;
    plain[0]=0xcc;p=99;if(LT_COpen(NULL,public_key,envelope,n,plain,sizeof(plain),&p)!=LT_C_ARGUMENT||p||plain[0])return 8;
    LT_MacCryptoKeyFree(private_key);LT_MacCryptoKeyFree(public_key);LT_MacCryptoKeyFree(NULL);LT_MacCtrFree(NULL);
    puts("PASS true C11 crypto ABI: key handles, seal/open/verify, ownership, capacity and fail-closed outputs");return 0;
}
