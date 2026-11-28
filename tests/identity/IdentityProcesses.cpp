#include "../../platform/macos/MacIdentity.h"
#include <array>
#include <cstdlib>
#include <iostream>
#include <sys/wait.h>
#include <unistd.h>
namespace {
bool readChild(std::array<uint8_t,68> &token,bool changeEnvironment) {
    int channel[2];if(pipe(channel))return false;
    const pid_t pid=fork();
    if(pid<0){close(channel[0]);close(channel[1]);return false;}
    if(!pid){
        alarm(5);
        if(changeEnvironment){setenv("USER","identity-test-other-user",1);setenv("HOSTNAME","identity-test-other-host",1);}
        close(channel[0]);uint32_t n=0;std::array<uint8_t,68> local={};
        const bool ok=LT_MacIdentityRead(local.data(),68,&n)==0 && n==68 && write(channel[1],local.data(),68)==68;
        close(channel[1]);_exit(ok?0:1);
    }
    close(channel[1]);size_t used=0;
    while(used<token.size()) {const auto n=read(channel[0],token.data()+used,token.size()-used);if(n<=0)break;used+=static_cast<size_t>(n);}
    close(channel[0]);int status=0;
    return waitpid(pid,&status,0)==pid && WIFEXITED(status) && WEXITSTATUS(status)==0 && used==68;
}
}
int main(){
    alarm(15);
    std::array<uint8_t,68> a={},b={};
    if(!readChild(a,false) || !readChild(b,true) || a!=b){std::cerr<<"FAIL independent machine identity reads (no values logged)\n";return 1;}
    if(a[0]!='L'||a[1]!='T'||a[2]!='3'||a[3]!='-')return 2;
    for(size_t i=4;i<a.size();++i)if(!((a[i]>='0'&&a[i]<='9')||(a[i]>='a'&&a[i]<='f')))return 3;
    std::cout<<"PASS two independent processes: machine identities equal=true, format_valid=true; raw UUID/token withheld\n";
}
