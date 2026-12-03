#import <Cocoa/Cocoa.h>
#import "CoreRuntime.h"
#import "MessageCenter.h"
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
static void check(BOOL ok,const char *message){if(!ok){fprintf(stderr,"FAIL %s\n",message);exit(1);}}
@interface RuntimeHost : NSObject <LTIPCoreHost>
@property(assign) NSUInteger errors;
@end
@implementation RuntimeHost
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)code text:(NSString *)text{(void)code;(void)text;self.errors++;}
- (void)coreReceivedMessage:(RecvMessage *)message{(void)message;}
@end
// Exercise original broadcastEntry without opening sockets or sending any bytes.
@interface OfflineCenter : MessageCenter
@property(assign) NSUInteger sends;
@end
@implementation OfflineCenter
- (void)sendBroadcast:(UInt32)command data:(NSData *)data{(void)command;(void)data;self.sends++;}
- (NSData *)makeEntryMessageData{return [NSData data];}
@end
static dispatch_time_t deadline(void){return dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC);}
int main(void){@autoreleasepool{
    RuntimeHost *host=[RuntimeHost new];
    LTIPRuntime *runtime=[[LTIPRuntime alloc]initWithHost:host generation:41];
    OfflineCenter *engine=[OfflineCenter new];engine.lt_host=host;engine.lt_runtime=runtime;
    [engine broadcastEntry];
    check(engine.sends==2 && runtime.outstanding==1,"Original entry schedules owned delayed resend");
    check(runtime.generation==41,"Immutable runtime generation");
    [runtime stopAndWait];
    check(runtime.outstanding==0 && engine.sends==2,"Stop cancels original delayed resend");
    check(![engine lt_scheduleAfter:0 work:^{abort();}],"Actual engine seam rejects stopped work");
    check(host.errors==1,"Rejected original work reports explicit failure");
    engine.lt_runtime=nil;engine.lt_host=nil;

    runtime=[[LTIPRuntime alloc]initWithHost:host generation:42];
    __block NSUInteger executions=0;
    for(NSUInteger i=0;i<64;i++)check([runtime scheduleAfter:60LL*NSEC_PER_SEC work:^{executions++;}],"Bounded registration");
    check(runtime.outstanding==64,"Reservations include every pending task");
    check(![runtime scheduleAfter:0 work:^{executions++;}],"Task 65 refused before registration");
    [runtime stopAndWait];[runtime stopAndWait];
    check(runtime.outstanding==0 && executions==0,"Stop releases all pending work; idempotent");

    runtime=[[LTIPRuntime alloc]initWithHost:host generation:43];
    dispatch_semaphore_t fired=dispatch_semaphore_create(0);
    check([runtime scheduleAfter:1*NSEC_PER_MSEC work:^{executions++;dispatch_semaphore_signal(fired);}],"Schedule live task");
    check(dispatch_semaphore_wait(fired,deadline())==0,"Task actually executes");
    [runtime stopAndWait];check(executions==1 && runtime.outstanding==0,"Executing task returns reservation");

    runtime=[[LTIPRuntime alloc]initWithHost:host generation:44];
    dispatch_semaphore_t entered=dispatch_semaphore_create(0),release=dispatch_semaphore_create(0);
    dispatch_semaphore_t stopping=dispatch_semaphore_create(0),stopped=dispatch_semaphore_create(0);
    check([runtime scheduleAfter:0 work:^{dispatch_semaphore_signal(entered);dispatch_semaphore_wait(release,DISPATCH_TIME_FOREVER);executions++;}],"Schedule blocking synthetic task");
    check(dispatch_semaphore_wait(entered,deadline())==0,"Task entered before Stop");
    LTIPRuntime *closing=runtime;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{dispatch_semaphore_signal(stopping);[closing stopAndWait];dispatch_semaphore_signal(stopped);});
    check(dispatch_semaphore_wait(stopping,deadline())==0,"Stop caller started");
    check(dispatch_semaphore_wait(stopped,dispatch_time(DISPATCH_TIME_NOW,50*NSEC_PER_MSEC))!=0,"Stop cannot return while work uses its context");
    dispatch_semaphore_signal(release);
    check(dispatch_semaphore_wait(stopped,deadline())==0,"Stop returns after running work finishes");
    check(executions==2 && runtime.outstanding==0,"No executing work survives Stop barrier");

    runtime=[[LTIPRuntime alloc]initWithHost:host generation:45];
    check([runtime scheduleAfter:0 work:^{dispatch_semaphore_signal(entered);[NSException raise:@"TEST" format:@"Synthetic work failure"];}],"Schedule throwing task");
    check(dispatch_semaphore_wait(entered,deadline())==0,"Throwing task entered");
    // Queue a second task to prove the first exception was contained.
    check([runtime scheduleAfter:1*NSEC_PER_MSEC work:^{dispatch_semaphore_signal(fired);}],"Exception does not break admission");
    check(dispatch_semaphore_wait(fired,deadline())==0,"Queue survives task exception");
    [runtime stopAndWait];check(runtime.outstanding==0 && host.errors==2,"Exception returns budget and reports on captured host");
    runtime=[[LTIPRuntime alloc]initWithHost:host generation:46];
    __weak NSObject *probe;
    @autoreleasepool {
        NSObject *captured=[NSObject new];probe=captured;
        check([runtime scheduleAfter:60LL*NSEC_PER_SEC work:^{(void)[captured description];}],"Schedule retained context");
    }
    check(probe!=nil,"Pending work owns captured context");
    [runtime stopAndWait];check(probe==nil,"Cancellation releases captured context immediately");

    for(NSUInteger round=0;round<20;round++){
        LTIPRuntime *racing=[[LTIPRuntime alloc]initWithHost:host generation:100+round];
        dispatch_group_t group=dispatch_group_create();
        for(NSUInteger i=0;i<32;i++)dispatch_group_async(group,dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{
            (void)[racing scheduleAfter:60LL*NSEC_PER_SEC work:^{abort();}];
        });
        dispatch_group_async(group,dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{[racing stopAndWait];});
        check(dispatch_group_wait(group,deadline())==0,"Concurrent registration and Stop finish");
        check(racing.outstanding==0 && ![racing scheduleAfter:0 work:^{abort();}],"No reservations/work survive concurrent Stop");
    }
    puts("PASS B2 delayed runtime: original resend seam, fixed generation, bounded tasks, cancel, execution barrier, exception cleanup; no network");
}return 0;}
