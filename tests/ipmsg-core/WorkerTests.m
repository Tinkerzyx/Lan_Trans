#import <Cocoa/Cocoa.h>
#import "CoreRuntime.h"
#import "MessageCenter.h"
#import "RecvMessage.h"
#include <sys/socket.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
static void check(BOOL ok,const char *message){if(!ok){fprintf(stderr,"FAIL %s\n",message);exit(1);}}
static dispatch_time_t deadline(void){return dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC);}
@interface MessageCenter (WorkerProbe)
@property(assign) int udpSocket,tcpSocket;
@property(strong) NSLock *udpServerLock,*tcpServerLock;
- (BOOL)lt_startupServer;
- (void)udpServerThread:(id)object;
- (void)tcpServerThread:(id)object;
@end
@interface WorkerHost : NSObject <LTIPCoreHost>
@property(assign) NSUInteger errors,messages;
@property(strong) dispatch_semaphore_t received;
@end
@implementation WorkerHost
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)code text:(NSString *)text{(void)code;(void)text;@synchronized(self){self.errors++;}}
- (void)coreReceivedMessage:(RecvMessage *)message{(void)message;self.messages++;dispatch_semaphore_signal(self.received);}
@end
// Test-only override never enters original crypto/bind startup.
@interface StartupHost : WorkerHost
@end
@implementation StartupHost
- (BOOL)coreNetworkReady{return YES;}
@end
@interface FailingCenter : MessageCenter
@property(assign) NSUInteger attempts;
@end
@implementation FailingCenter
- (BOOL)lt_startupServer {
    self.attempts++;
    check([self lt_startWorker:@selector(udpServerThread:) withObject:nil],"Partial startup registered before failure");
    return NO;
}
@end
static LTIPRuntime *make(WorkerHost *host,uint64_t generation){return [[LTIPRuntime alloc]initWithHost:host generation:generation];}
static BOOL busy(NSLock *lock){if([lock tryLock]){[lock unlock];return NO;}return YES;}
int main(void){@autoreleasepool{
    WorkerHost *host=[WorkerHost new];host.received=dispatch_semaphore_create(0);
    LTIPRuntime *runtime=make(host,101);
    dispatch_semaphore_t entered=dispatch_semaphore_create(0),release=dispatch_semaphore_create(0),done=dispatch_semaphore_create(0);
    for(NSUInteger i=0;i<16;i++)check([runtime startWorker:^{dispatch_semaphore_signal(entered);dispatch_semaphore_wait(release,DISPATCH_TIME_FOREVER);}],"16 workers admitted");
    check(runtime.workers==16 && ![runtime startWorker:^{abort();}],"17th queued/running worker refused");
    for(NSUInteger i=0;i<16;i++)check(dispatch_semaphore_wait(entered,deadline())==0,"Workers actually entered");
    LTIPRuntime *closing=runtime;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{[closing stopAndWait];dispatch_semaphore_signal(done);});
    NSDate *until=[NSDate dateWithTimeIntervalSinceNow:2];
    while(!runtime.isStopping && until.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.001];
    check(runtime.isStopping && ![runtime startWorker:^{abort();}],"Stop closes worker admission");
    check(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_MSEC))!=0,"Stop waits for executing workers");
    for(NSUInteger i=0;i<16;i++)dispatch_semaphore_signal(release);
    check(dispatch_semaphore_wait(done,deadline())==0 && runtime.workers==0,"Stop waits all worker completions");

    // AF_UNIX socketpairs exercise the original idle select loops without any
    // IP bind/listen, packet, discovery, key or user-data access.
    int udp[2],tcp[2];check(socketpair(AF_UNIX,SOCK_DGRAM,0,udp)==0 && socketpair(AF_UNIX,SOCK_STREAM,0,tcp)==0,"Local IPC sockets");
    MessageCenter *engine=[MessageCenter new];runtime=make(host,102);engine.lt_host=host;engine.lt_runtime=runtime;
    engine.udpSocket=udp[0];engine.tcpSocket=tcp[0];
    check([engine lt_startWorker:@selector(udpServerThread:) withObject:nil],"Register original UDP method");
    check([engine lt_startWorker:@selector(tcpServerThread:) withObject:nil],"Register original TCP method");
    until=[NSDate dateWithTimeIntervalSinceNow:2];
    while((!busy(engine.udpServerLock)||!busy(engine.tcpServerLock)) && until.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.001];
    check(busy(engine.udpServerLock)&&busy(engine.tcpServerLock),"Both actual original select loops entered");
    check([engine shutdownServer] && runtime.workers==0,"Original shutdown drains registered workers");
    check(engine.udpSocket==-1 && engine.tcpSocket==-1,"Listeners detached after completion");
    errno=0;check(fcntl(udp[0],F_GETFD)==-1 && errno==EBADF,"UDP descriptor closed");
    errno=0;check(fcntl(tcp[0],F_GETFD)==-1 && errno==EBADF,"TCP descriptor closed");
    close(udp[1]);close(tcp[1]);engine.lt_runtime=nil;engine.lt_host=nil;

    StartupHost *ready=[StartupHost new];
    FailingCenter *partial=[FailingCenter new];LTIPRuntime *failed=make(ready,104);
    partial.lt_host=ready;partial.lt_runtime=failed;
    check(socketpair(AF_UNIX,SOCK_DGRAM,0,udp)==0,"Partial startup IPC socket");
    partial.udpSocket=udp[0];
    check(![partial startupServer] && failed.workers==0 && failed.isStopping,"Partial startup failure drains even queued listener");
    check(partial.udpSocket==-1,"Partial startup failure closes descriptor");
    check(![partial startupServer] && partial.attempts==1,"Duplicate startup never closes/reopens worker descriptors");
    close(udp[1]);partial.lt_runtime=nil;partial.lt_host=nil;

    engine=[MessageCenter new];runtime=make(host,103);engine.lt_host=host;engine.lt_runtime=runtime;
    RecvMessage *message=[RecvMessage new];message.message=@"isolated original message";
    check([engine lt_startWorker:@selector(processReceivedMessage:) withObject:message],"Register original received-message method");
    check(dispatch_semaphore_wait(host.received,deadline())==0,"Actual original message reaches immutable host");
    check(![engine lt_startWorker:@selector(downloadThread:) withObject:nil] && ![engine lt_startWorker:@selector(tcpConnectionThread:) withObject:nil],"Unadapted attachment workers explicitly blocked");
    [engine shutdownServer];check(host.messages==1 && runtime.workers==0,"Message worker completes before context release");
    engine.lt_runtime=nil;engine.lt_host=nil;

    // Register and immediately stop: even a not-yet-entered task is accounted for.
    for(NSUInteger i=0;i<40;i++){
        LTIPRuntime *racing=make(host,200+i);
        dispatch_group_t group=dispatch_group_create();
        for(NSUInteger n=0;n<24;n++)dispatch_group_async(group,dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{
            (void)[racing startWorker:^{(void)[racing isStopping];}];
        });
        dispatch_group_async(group,dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{[racing stopAndWait];});
        check(dispatch_group_wait(group,deadline())==0 && racing.workers==0,"Concurrent registration/Stop drains queued and running tasks");
    }
    runtime=make(host,300);
    LTIPRuntime *own=runtime;
    NSUInteger previousErrors=host.errors;
    check([runtime startWorker:^{[own stopAndWait];}],"Schedule self-Stop rejection");
    check([runtime startWorker:^{dispatch_semaphore_signal(entered);}],"Queue survives worker exception");
    check(dispatch_semaphore_wait(entered,deadline())==0,"Surviving worker ran");
    // Wait for the first worker to hit the explicit exception before closing.
    until=[NSDate dateWithTimeIntervalSinceNow:2];
    while(runtime.workers && until.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.001];
    [runtime stopAndWait];check(runtime.workers==0 && host.errors==previousErrors+1,"Self-Stop throws, reports and releases worker reservation");
    puts("PASS B2 workers: 16/17 admission, Stop barrier, original idle UDP/TCP loops on IPC, descriptor cleanup, original message host, attachment gates, registration races, self-Stop rejection");
}return 0;}
