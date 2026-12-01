#import "CoreListener.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/select.h>
#include <unistd.h>
#include <ifaddrs.h>
#include <net/if.h>
@interface MessageCenter (LTIPListenerSocket)
@property(assign) int udpSocket;
@property(assign) int tcpSocket;
@end
NSArray<NSDictionary *> *LTIPBroadcastEndpoints(void) {
    struct ifaddrs *list=NULL;if(getifaddrs(&list)<0)return nil;
    NSMutableArray *out=[NSMutableArray new];
    @try {for(struct ifaddrs *p=list;p;p=p->ifa_next){
        if(!p->ifa_addr||p->ifa_addr->sa_family!=AF_INET||!p->ifa_dstaddr||
           (p->ifa_flags&(IFF_UP|IFF_BROADCAST))!=(IFF_UP|IFF_BROADCAST)||(p->ifa_flags&IFF_LOOPBACK))continue;
        struct sockaddr_in *address=(struct sockaddr_in *)p->ifa_dstaddr;
        if(address->sin_family!=AF_INET||!address->sin_addr.s_addr)continue;
        NSDictionary *endpoint=@{@"address":[NSData dataWithBytes:&address->sin_addr.s_addr length:4],@"port":@2425};
        if(![out containsObject:endpoint]){if(out.count>=16)return nil;[out addObject:endpoint];}
    }return [out copy];} @finally {freeifaddrs(list);}
}
@implementation MessageCenter (LTIPListener)
- (void)lt_sendGoodbyePackets:(NSArray<NSDictionary *> *)packets {
    if(self.udpSocket<0||!self.lt_runtime.isStopping)return;
    for(NSDictionary *record in packets){
        NSData *packet=record[@"packet"],*address=record[@"owner"][@"address"];
        if(address.length!=4||!packet.length||packet.length>4096)continue;
        struct sockaddr_in to={0};to.sin_family=AF_INET;to.sin_port=htons([record[@"owner"][@"port"]unsignedShortValue]);memcpy(&to.sin_addr,address.bytes,4);
        // Quiesced original socket; no retry or waiting during shutdown.
        (void)sendto(self.udpSocket,packet.bytes,packet.length,MSG_DONTWAIT,(struct sockaddr *)&to,sizeof(to));
    }
}
- (int32_t)lt_bindTCPAddress:(uint32_t)address port:(uint16_t)port boundPort:(uint16_t *)boundPort {
    if(!boundPort)return LT_IC_ARGUMENT;*boundPort=0;
    if(self.tcpSocket!=-1)return LT_IC_BUSY;
    if(!self.lt_runtime||self.lt_runtime.isStopping)return LT_IC_NOT_READY;
    int fd=socket(AF_INET,SOCK_STREAM,0);if(fd<0)return LT_IC_ERROR;
    int result=LT_IC_ERROR,yes=1,flags=fcntl(fd,F_GETFL,0),df=fcntl(fd,F_GETFD,0);
    if(fd>=FD_SETSIZE){result=LT_IC_LIMIT;goto cleanup;}
    if(flags<0||df<0||fcntl(fd,F_SETFL,flags|O_NONBLOCK)<0||fcntl(fd,F_SETFD,df|FD_CLOEXEC)<0||setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&yes,sizeof(yes))<0||setsockopt(fd,SOL_SOCKET,SO_REUSEADDR,&yes,sizeof(yes))<0)goto cleanup;
    struct sockaddr_in local={0};local.sin_family=AF_INET;local.sin_addr.s_addr=address;local.sin_port=htons(port);
    if(bind(fd,(struct sockaddr *)&local,sizeof(local))<0){if(errno==EADDRINUSE)result=LT_IC_BUSY;goto cleanup;}
    if(listen(fd,4)<0)goto cleanup;
    socklen_t length=sizeof(local);if(getsockname(fd,(struct sockaddr *)&local,&length)<0||!local.sin_port)goto cleanup;
    self.tcpSocket=fd;*boundPort=ntohs(local.sin_port);return LT_IC_OK;
cleanup:close(fd);return result;
}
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
