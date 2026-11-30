#import "CoreListener.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/select.h>
#include <unistd.h>
@interface MessageCenter (LTIPListenerSocket)
@property(assign) int udpSocket;
@end
@implementation MessageCenter (LTIPListener)
- (int32_t)lt_bindUDPAddress:(uint32_t)address port:(uint16_t)port boundPort:(uint16_t *)boundPort {
    if(!boundPort)return LT_IC_ARGUMENT;
    *boundPort=0;
    if(self.udpSocket!=-1)return LT_IC_BUSY;
    if(!self.lt_runtime||self.lt_runtime.isStopping)return LT_IC_NOT_READY;
    int fd=socket(AF_INET,SOCK_DGRAM,0);
    if(fd<0)return LT_IC_ERROR;
    // The original receive worker uses select/FD_SET.
    if(fd>=FD_SETSIZE){close(fd);return LT_IC_LIMIT;}
    int result=LT_IC_ERROR;
    // Deliberately omit SO_REUSEADDR/SO_REUSEPORT: one owner per endpoint.
    int size=131072,yes=1,flags=fcntl(fd,F_GETFL,0),descriptorFlags=fcntl(fd,F_GETFD,0);
    if(flags<0||descriptorFlags<0||fcntl(fd,F_SETFL,flags|O_NONBLOCK)<0||
       fcntl(fd,F_SETFD,descriptorFlags|FD_CLOEXEC)<0||
       setsockopt(fd,SOL_SOCKET,SO_BROADCAST,&yes,sizeof(yes))<0||
       setsockopt(fd,SOL_SOCKET,SO_SNDBUF,&size,sizeof(size))<0||
       setsockopt(fd,SOL_SOCKET,SO_RCVBUF,&size,sizeof(size))<0)goto cleanup;
    struct sockaddr_in local={0};local.sin_family=AF_INET;local.sin_addr.s_addr=address;local.sin_port=htons(port);
    if(bind(fd,(struct sockaddr *)&local,sizeof(local))<0){if(errno==EADDRINUSE)result=LT_IC_BUSY;goto cleanup;}
    socklen_t length=sizeof(local);
    if(getsockname(fd,(struct sockaddr *)&local,&length)<0||length!=sizeof(local)||!local.sin_port)goto cleanup;
    self.udpSocket=fd;*boundPort=ntohs(local.sin_port);return LT_IC_OK;
cleanup:
    close(fd);return result;
}
@end
