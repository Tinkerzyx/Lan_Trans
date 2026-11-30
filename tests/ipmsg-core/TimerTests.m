#import <Cocoa/Cocoa.h>
#import "CoreRuntime.h"
#import "MessageCenter.h"
#import "Config.h"
#import "UserManager.h"
#import "UserInfo.h"
#import "SendMessage.h"
#import "SendAttachment.h"
#import "RetryInfo.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static void check(BOOL ok,const char *message){if(!ok){fprintf(stderr,"FAIL %s\n",message);exit(1);}}
static dispatch_time_t deadline(void){return dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC);}
@interface MessageCenter (TimerProbe)
@property(strong) NSMutableDictionary<NSString *,RetryInfo *> *sendList;
- (void)retryMessage:(LTIPTimer *)timer;
- (BOOL)lt_scheduleRetry:(RetryInfo *)retry interval:(NSTimeInterval)interval;
- (BOOL)lt_scheduleExpiry:(SendAttachment *)attach interval:(NSTimeInterval)interval;
- (void)addAttachment:(SendAttachment *)attach;
- (void)processReceiveMessageBuffer:(char *)buffer length:(ssize_t)length from:(struct sockaddr_in)address;
@end
@interface TimerHost : NSObject <LTIPCoreHost>
@property(strong) dispatch_semaphore_t exhausted;
@property(copy) void (^onExhausted)(void);
@property(assign) NSUInteger expiryNotices,rejections;
@end
@implementation TimerHost
- (BOOL)coreNetworkReady{return NO;}
- (NSString *)coreHostName{return @"TEST";}
- (uint32_t)coreIPv4Address{return 0;}
- (void)coreReport:(NSString *)code text:(NSString *)text{
    (void)text;if([code isEqualToString:@"retry_exhausted"]){if(self.onExhausted)self.onExhausted();dispatch_semaphore_signal(self.exhausted);}
    if([code isEqualToString:@"retry_timer_rejected"])self.rejections++;
    if([code isEqualToString:@"attachments_changed"])self.expiryNotices++;
}
- (void)coreReceivedMessage:(RecvMessage *)message{(void)message;}
@end
@interface OfflineSender : MessageCenter
@property(assign) NSUInteger sends;
@end
@implementation OfflineSender
- (NSInteger)sendTo:(UserInfo *)user packetNo:(NSInteger)packet command:(UInt32)command message:(NSString *)message option:(NSString *)option {
    (void)user;(void)command;(void)message;(void)option;self.sends++;return packet;
}
@end
static OfflineSender *engine(TimerHost *host,uint64_t generation){
    OfflineSender *value=[OfflineSender new];value.lt_host=host;
    value.lt_runtime=[[LTIPRuntime alloc]initWithHost:host generation:generation];
    [value lt_bindContext:[Config new] users:[UserManager new]];return value;
}
static void detach(OfflineSender *value){[value shutdownServer];value.lt_runtime=nil;value.lt_host=nil;[value lt_bindContext:nil users:nil];}
int main(void){@autoreleasepool{
    TimerHost *host=[TimerHost new];host.exhausted=dispatch_semaphore_create(0);
    LTIPRuntime *runtime=[[LTIPRuntime alloc]initWithHost:host generation:1];
    dispatch_semaphore_t fired=dispatch_semaphore_create(0);
    __block NSUInteger ticks=0;
    NSMutableString *key=[@"fixed key" mutableCopy];
    LTIPTimer *periodic=[runtime timerWithInterval:0.005 repeats:YES userInfo:key block:^(LTIPTimer *timer){
        ticks++;check([timer.userInfo isEqual:@"fixed key"],"Immutable timer key");
        if(ticks==3){[timer invalidate];dispatch_semaphore_signal(fired);}
    }];
    [key appendString:@" changed by caller"];
    check(periodic!=nil && dispatch_semaphore_wait(fired,deadline())==0,"Repeating timer works without main run loop");
    check([runtime scheduleAfter:20*NSEC_PER_MSEC work:^{dispatch_semaphore_signal(fired);}],"Post-cancel sentinel");
    check(dispatch_semaphore_wait(fired,deadline())==0 && ticks==3 && !periodic.isValid,"Self cancellation prevents subsequent ticks");
    [runtime stopAndWait];check(runtime.outstanding==0,"Repeating timer releases reservation");

    runtime=[[LTIPRuntime alloc]initWithHost:host generation:2];
    NSMutableArray<LTIPTimer *> *held=[NSMutableArray new];
    for(NSUInteger i=0;i<64;i++){
        LTIPTimer *timer=[runtime timerWithInterval:86400 repeats:NO userInfo:nil block:^(LTIPTimer *t){(void)t;abort();}];
        check(timer!=nil,"Original 24-hour expiry supported");[held addObject:timer];
    }
    check(![runtime timerWithInterval:1 repeats:YES userInfo:nil block:^(LTIPTimer *t){(void)t;abort();}],"Timer 65 rejected");
    check(![runtime scheduleAfter:0 work:^{abort();}],"Timers share delayed task budget");
    [runtime stopAndWait];for(LTIPTimer *timer in held)check(!timer.isValid,"Stop invalidates every handle");
    check(runtime.outstanding==0,"Stop releases all timer slots");

    runtime=[[LTIPRuntime alloc]initWithHost:host generation:3];
    dispatch_semaphore_t entered=dispatch_semaphore_create(0),release=dispatch_semaphore_create(0),stopped=dispatch_semaphore_create(0);
    LTIPTimer *blocked=[runtime timerWithInterval:0.001 repeats:YES userInfo:nil block:^(LTIPTimer *timer){(void)timer;dispatch_semaphore_signal(entered);dispatch_semaphore_wait(release,DISPATCH_TIME_FOREVER);}];
    check(dispatch_semaphore_wait(entered,deadline())==0,"Timer entered");
    [blocked invalidate];check(!blocked.isValid,"Invalidate does not wait under caller's legacy lock");
    LTIPRuntime *closing=runtime;dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{[closing stopAndWait];dispatch_semaphore_signal(stopped);});
    check(dispatch_semaphore_wait(stopped,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_MSEC))!=0,"Stop waits in-flight timer");
    dispatch_semaphore_signal(release);check(dispatch_semaphore_wait(stopped,deadline())==0 && runtime.outstanding==0,"In-flight timer finishes before Stop returns");

    struct sockaddr_in address={0};address.sin_family=AF_INET;
    UserInfo *user=[UserInfo userWithHostName:@"HOST" logOnName:@"TEST" address:&address];
    OfflineSender *sender=engine(host,4);SendMessage *message=[SendMessage new];message.packetNo=7;message.message=@"synthetic retry";
    [sender sendMessage:message to:@[user]];
    check(sender.sends==1 && sender.lt_runtime.outstanding==1,"Actual sendMessage arms owned original retry");
    check(dispatch_semaphore_wait(host.exhausted,deadline())==0,"Original retry exhausts without a UI run loop");
    [sender shutdownServer];check(sender.sends==4 && sender.sendList.count==0,"Original 0.75-second / three-retry policy retained");detach(sender);

    sender=engine(host,5);message.packetNo=8;[sender sendMessage:message to:@[user]];
    RetryInfo *retry=sender.sendList.allValues.firstObject;LTIPTimer *ackTimer=retry.retryTimer;
    char ack[]="1:900:TEST:HOST:33:8";
    [sender processReceiveMessageBuffer:ack length:(ssize_t)strlen(ack) from:address];
    check(sender.sendList.count==0 && !ackTimer.isValid,"Actual legacy RECVMSG parser cancels matching timer");
    check([sender.lt_runtime scheduleAfter:850*NSEC_PER_MSEC work:^{dispatch_semaphore_signal(fired);}],"Observe past next original retry tick");
    check(dispatch_semaphore_wait(fired,deadline())==0 && sender.sends==1,"ACK prevents future retry sends");detach(sender);

    sender=engine(host,8);message.packetNo=9;
    [sender sendMessage:message to:@[user]];LTIPTimer *old=sender.sendList.allValues.firstObject.retryTimer;
    [sender sendMessage:message to:@[user]];RetryInfo *replacement=sender.sendList.allValues.firstObject;
    check(!old.isValid && replacement.retryTimer!=old && replacement.retryTimer.isValid,"Duplicate key replaces and invalidates old timer");
    [sender retryMessage:old];check(sender.sends==2 && replacement.retryCount==0,"Stale timer cannot resend replacement record");detach(sender);

    sender=engine(host,9);OfflineSender *publishing=sender;
    RetryInfo *unpublished=[RetryInfo infoWithPacketNo:10 command:0x120 to:user message:@"publication race" option:nil];
    sender.sendList[unpublished.identifyKey]=unpublished;
    check([sender.lt_runtime scheduleAfter:0 work:^{dispatch_semaphore_signal(entered);dispatch_semaphore_wait(release,DISPATCH_TIME_FOREVER);}],"Hold actual timer registration queue");
    check(dispatch_semaphore_wait(entered,deadline())==0,"Registration blocker entered");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{
        check([publishing lt_scheduleRetry:unpublished interval:0.75],"Register after ACK race");dispatch_semaphore_signal(fired);
    });
    // The source queue is held, so publication cannot complete before this ACK.
    char earlyAck[]="1:901:TEST:HOST:33:10";
    [sender processReceiveMessageBuffer:earlyAck length:(ssize_t)strlen(earlyAck) from:address];
    dispatch_semaphore_signal(release);
    check(dispatch_semaphore_wait(fired,deadline())==0,"Registration completes after ACK");
    check(sender.sendList.count==0 && unpublished.retryTimer==nil,"Early ACK cannot be undone by late timer publication");detach(sender);

    sender=engine(host,10);NSUInteger rejectedBefore=host.rejections;
    for(NSUInteger i=0;i<64;i++)check([sender.lt_runtime timerWithInterval:86400 repeats:NO userInfo:nil block:^(LTIPTimer *t){(void)t;abort();}]!=nil,"Fill timer slots for actual sendMessage");
    [sender sendMessage:message to:@[user]];
    check(sender.sendList.count==0 && host.rejections==rejectedBefore+1,"Failed retry registration removes record and reports explicitly");detach(sender);

    // Pause the OLD tick after it passed the entry check, at its exhaustion
    // report, before cleanup. Replacement must happen inside this window.
    sender=engine(host,11);OfflineSender *concurrentSender=sender;message.packetNo=12;
    host.onExhausted=^{dispatch_semaphore_signal(entered);dispatch_semaphore_wait(release,DISPATCH_TIME_FOREVER);};
    [sender sendMessage:message to:@[user]];
    RetryInfo *expiring=sender.sendList.allValues.firstObject;expiring.retryCount=3;
    check(dispatch_semaphore_wait(entered,deadline())==0,"Old tick already acquired record and entered exhaustion");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{[concurrentSender sendMessage:message to:@[user]];dispatch_semaphore_signal(fired);});
    __block RetryInfo *newRecord=nil;NSDate *replacementDeadline=[NSDate dateWithTimeIntervalSinceNow:2];
    while(!newRecord && replacementDeadline.timeIntervalSinceNow>0){
        @synchronized(sender.sendList){RetryInfo *current=sender.sendList[expiring.identifyKey];if(current && current!=expiring)newRecord=current;}
        if(!newRecord)[NSThread sleepForTimeInterval:0.001];
    }
    check(newRecord!=nil,"Same-key replacement inserted while old exhaustion is paused");
    dispatch_semaphore_signal(release);
    check(dispatch_semaphore_wait(fired,deadline())==0 && dispatch_semaphore_wait(host.exhausted,deadline())==0,"Both replacement registration and old exhaustion finish");
    host.onExhausted=nil;
    @synchronized(sender.sendList){check(sender.sendList[expiring.identifyKey]==newRecord && newRecord.retryTimer.isValid,"Old exhaustion cannot remove replacement or its new timer");}
    NSDate *retryDeadline=[NSDate dateWithTimeIntervalSinceNow:2];
    while(sender.sends<3 && retryDeadline.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.001];
    check(sender.sends==3,"Replacement timer actually retries after old exhaustion completes");
    char replacementAck[]="1:902:TEST:HOST:33:12";
    [sender processReceiveMessageBuffer:replacementAck length:(ssize_t)strlen(replacementAck) from:address];
    check(!newRecord.retryTimer.isValid && sender.sendList.count==0,"Replacement remains correctly ACK-cancellable");detach(sender);

    sender=engine(host,6);SendAttachment *attachment=[SendAttachment new];attachment.packetNo=10;attachment.fileID=1;
    NSUInteger notices=host.expiryNotices;[sender addAttachment:attachment];
    check([sender lt_scheduleExpiry:attachment interval:0.005],"Actual original attachment expiry helper");
    NSDate *until=[NSDate dateWithTimeIntervalSinceNow:2];
    while(sender.sentAttachments.count && until.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.001];
    check(sender.sentAttachments.count==0,"Expiry removes original attachment record");
    [sender shutdownServer];check(!attachment.trashTimer.isValid && host.expiryNotices==notices+2,"Expiry completes and uses session host notices");detach(sender);

    sender=engine(host,7);attachment=[SendAttachment new];[sender addAttachment:attachment];
    check([sender lt_scheduleExpiry:attachment interval:86400],"Long expiry registered");
    [sender removeAttachment:attachment];check(!attachment.trashTimer.isValid,"Removal cancels even externally retained attachment");detach(sender);
    puts("PASS B2 timers: shared limits, repeat/self-cancel, Stop barrier, original retry/exhaustion, original RECVMSG ACK cancellation, attachment expiry/removal without network or run loop");
}return 0;}
