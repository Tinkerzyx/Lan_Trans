#import "RecvAttachment.h"
#include "../../../shared/engine/FileWire.h"
#import <Cocoa/Cocoa.h>
#import "LanTransIPCore.h"
#import "CoreProviders.h"
#import "MessageCenter.h"
#import "RecvMessage.h"
#import "RecvFile.h"
#import "RecvClipboard.h"
#import "UserInfo.h"
#import "UserManager.h"
#import "Config.h"
#import "CoreRuntime.h"
#import "CoreChatLane.h"
#import "CorePeerDirectory.h"
#import "CoreListener.h"
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#ifdef LANTRANS_IPCORE_TESTING
#import "CoreTesting.h"
#include <stdatomic.h>
static _Atomic(uint64_t) completedTestCallbacks;
#endif
@interface MessageCenter (CoreParser)
@property(assign) int udpSocket;
@property(assign) int tcpSocket;
- (void)parseReceivedAttachments:(NSString *)text to:(RecvMessage *)message;
- (void)processReceiveMessageBuffer:(char *)buffer length:(ssize_t)length from:(struct sockaddr_in)address;
@end
static void *queueKey=&queueKey;
static dispatch_queue_t coreQueue(void) {
    static dispatch_queue_t queue; static dispatch_once_t once;
    dispatch_once(&once, ^{ queue=dispatch_queue_create("LanTrans.upstream-core",DISPATCH_QUEUE_SERIAL); dispatch_queue_set_specific(queue,queueKey,queueKey,NULL); });
    return queue;
}
static int32_t run(int32_t (^operation)(void)) {
    __block int32_t result=LT_IC_ERROR;
    void (^body)(void)=^{ @autoreleasepool { @try { result=operation(); } @catch(NSException *error) { (void)error; result=LT_IC_ERROR; } } };
    if(dispatch_get_specific(queueKey)) body(); else dispatch_sync(coreQueue(),body);
    return result;
}
@interface MessageCenter (DirectoryHeaderInspection)
- (RecvAttachment *)parseAttachmentBuffer:(NSString *)buffer needReadModTime:(BOOL)flag;
@end
static BOOL directoryHex(NSString *text,uint64_t *out) {
 NSData *bytes=[text dataUsingEncoding:NSASCIIStringEncoding];if(!bytes.length||bytes.length>16)return NO;
 uint64_t value=0;const uint8_t *p=bytes.bytes;
 for(NSUInteger i=0;i<bytes.length;i++){uint8_t c=p[i];unsigned n;
  if(c>='0'&&c<='9')n=c-'0';else if(c>='a'&&c<='f')n=c-'a'+10;else if(c>='A'&&c<='F')n=c-'A'+10;else return NO;
  value=(value<<4)|n;
 }*out=value;return YES;
}
int32_t LT_ICDirectoryHeaderRead(const uint8_t *bytes,uint32_t length,LT_ICDirectoryHeader *out) {
 if(out)memset(out,0,sizeof(*out));if(!bytes||!out||length<8||length>8192||memchr(bytes,0,length)||bytes[4]!=':'||bytes[length-1]!=':')return LT_IC_ARGUMENT;
 for(unsigned i=0;i<4;i++)if(!((bytes[i]>='0'&&bytes[i]<='9')||(bytes[i]>='a'&&bytes[i]<='f')||(bytes[i]>='A'&&bytes[i]<='F')))return LT_IC_ARGUMENT;
 @autoreleasepool { @try {
  NSData *data=[NSData dataWithBytes:bytes length:length];
  NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];if(!text)return LT_IC_ARGUMENT;
  uint64_t declared=0;if(!directoryHex([text substringToIndex:4],&declared)||declared!=length)return LT_IC_ARGUMENT;
  NSUInteger end=5;while(end<text.length){if([text characterAtIndex:end]==':'){if(end+1<text.length&&[text characterAtIndex:end+1]==':'){end+=2;continue;}break;}end++;}
  if(end>=text.length)return LT_IC_ARGUMENT;
  NSString *wireName=[text substringWithRange:NSMakeRange(5,end-5)];
  if(!wireName.length||[wireName rangeOfString:@"/"].location!=NSNotFound||[wireName rangeOfString:@"\\"].location!=NSNotFound)return LT_IC_ARGUMENT;
  NSArray *fields=[[text substringFromIndex:end+1]componentsSeparatedByString:@":"];
  if(fields.count<3||![fields.lastObject isEqual:@""])return LT_IC_ARGUMENT;
  uint64_t size=0,attr=0,mtime=0;if(!directoryHex(fields[0],&size)||!directoryHex(fields[1],&attr)||attr>UINT32_MAX)return LT_IC_ARGUMENT;
  uint32_t type=(uint32_t)attr&255;if(type<1||type>3||(type!=1&&size)||(type==3&&![wireName isEqual:@"."]))return LT_IC_ARGUMENT;
  BOOL hasMtime=NO;
  for(NSUInteger i=2;i+1<fields.count;i++){
   // Original Mac formatter emits an empty optional extension section.
   if([fields[i]length]==0)continue;
   NSArray *pair=[fields[i]componentsSeparatedByString:@"="];uint64_t key=0,value=0;
   if(pair.count!=2||!directoryHex(pair[0],&key)||!directoryHex(pair[1],&value)||key>UINT32_MAX||value>UINT32_MAX)return LT_IC_ARGUMENT;
   if(key==0x14){if(hasMtime)return LT_IC_ARGUMENT;hasMtime=YES;mtime=value;}
  }
  MessageCenter *parser=[MessageCenter new];RecvAttachment *entry=[parser parseAttachmentBuffer:[text substringFromIndex:5] needReadModTime:NO];
  AttachmentType expected=type==1?ATTACH_TYPE_REGULAR_FILE:type==2?ATTACH_TYPE_DIRECTORY:ATTACH_TYPE_RET_PARENT;
  NSData *name=[entry.name dataUsingEncoding:NSUTF8StringEncoding];
  if(!entry||entry.type!=expected||entry.size!=size||!name.length||name.length>255||(type!=3&&LT_FName(name.bytes,(uint32_t)name.length)))return LT_IC_ARGUMENT;
  LT_ICDirectoryHeader result={0};result.struct_size=sizeof(result);result.type=type;result.size=size;result.mtime=mtime;result.attribute=(uint32_t)attr;result.name_length=(uint32_t)name.length;memcpy(result.name,name.bytes,name.length);*out=result;return LT_IC_OK;
 } @catch(NSException *error){(void)error;return LT_IC_ERROR;} }
}
@class LTIPFacade;
@interface LTIPSubscription : NSObject <LTIPCoreHost>
@property(weak) LTIPFacade *owner;
@property(readonly) uint64_t generation;
- (instancetype)initWithOwner:(LTIPFacade *)owner generation:(uint64_t)generation;
@end
@interface LTIPFacade : NSObject
@property(strong) MessageCenter *engine;
@property(strong) Config *config;
@property(strong) LTIPRuntime *runtime;
@property(strong) LTIPPeerDirectory *chatLane;
@property(strong) UserManager *users;
@property(strong) LTIPSubscription *subscription;
@property(strong) NSLock *admission;
@property(assign) NSUInteger pendingCount, pendingBytes;
@property(assign) BOOL admissionClosed;
@property(assign) uint64_t generation;
@property(assign) uint64_t nextSequence;
@property(assign) BOOL closed;
@property(assign) uint32_t state;
@property(assign) int32_t lastStartError;
@property(assign) uint16_t boundPort;
@property(assign) BOOL away;
@property(strong) NSData *filePeer;
@property(assign) BOOL filesChecked;
@property(assign) BOOL inboxEnabled;
@property(assign) uint64_t nextFileTransfer;
#ifdef LANTRANS_IPCORE_TESTING
@property(assign) BOOL testStartEnabled;
@property(assign) uint16_t testStartPort;
@property(strong) NSArray *testAnnouncementTargets;
#endif
@property(assign) int32_t terminal;
@property(assign) LT_ICProviders *providers;
@property(strong) NSMutableArray<NSDictionary *> *events;
@property(assign) NSUInteger eventBytes;
@property(assign) uint64_t traceDiscarded;
- (BOOL)append:(uint32_t)kind code:(NSString *)code text:(NSString *)text peer:(NSString *)peer status:(int32_t)status metadata:(NSDictionary *)metadata;
- (void)receiveCode:(NSString *)code text:(NSString *)text peer:(NSString *)peer kind:(uint32_t)kind status:(int32_t)status generation:(uint64_t)generation;
- (void)close;
@end
static __weak LTIPFacade *preparedOwner;
@implementation LTIPFacade
- (void)dealloc { LT_ICProvidersFree(_providers); }

- (void)close {
    [self.admission lock];self.admissionClosed=YES;[self.admission unlock];
    if(!self.closed) ++self.generation;
    self.closed=YES;self.state=LT_IC_STATE_FAILED;self.boundPort=0;
    [self.runtime stopAndWait]; // No pump/receive work may race best-effort EXIT.
    [self.chatLane stopInbox];[self.chatLane stopFiles];self.filePeer=nil;self.filesChecked=NO; // Join file runner before original sockets/Store release.
    @try {[self.engine lt_sendGoodbyePackets:[self.chatLane goodbyePackets]];}
    @finally {[self.engine shutdownServer];} // fd closes only after EXIT attempt.
    [self.chatLane stop];self.engine.lt_chatLane=nil;self.chatLane=nil;
    self.engine.lt_host=nil;
    self.engine.lt_runtime=nil;self.runtime=nil;
    self.users.lt_usersChanged=nil;[self.users removeAllUsers];
    [self.engine lt_bindContext:nil users:nil];self.users=nil;self.config=nil;
    [self.events removeAllObjects]; self.eventBytes=0;
    LT_ICProvidersFree(self.providers); self.providers=NULL;
    if(preparedOwner==self)preparedOwner=nil;
}
- (BOOL)append:(uint32_t)kind code:(NSString *)code text:(NSString *)text peer:(NSString *)peer status:(int32_t)status metadata:(NSDictionary *)metadata {
    NSData *c=[code dataUsingEncoding:NSUTF8StringEncoding], *t=[text dataUsingEncoding:NSUTF8StringEncoding], *p=[peer dataUsingEncoding:NSUTF8StringEncoding];
    const NSUInteger bytes=c.length+t.length+p.length;
    if(!c||!t||!p||self.events.count>=128||bytes>65536||self.eventBytes+bytes>4*1024*1024||self.nextSequence==UINT64_MAX)return NO;
    NSMutableDictionary *record=[(metadata?:@{}) mutableCopy];
    record[@"kind"]=@(kind); record[@"code"]=c; record[@"text"]=t; record[@"peer"]=p; record[@"status"]=@(status);
    record[@"generation"]=@(self.generation); record[@"sequence"]=@(self.nextSequence++); record[@"bytes"]=@(bytes);
    record[@"data"]=(kind==LT_IC_OFFER||kind==LT_IC_MESSAGE)?t:c;
    [self.events addObject:record];self.eventBytes+=bytes;return YES;
}
- (void)receiveCode:(NSString *)code text:(NSString *)text peer:(NSString *)peer kind:(uint32_t)kind status:(int32_t)status generation:(uint64_t)generation {
    // Immutable subscription generation, checked before copying or scheduling.
    const NSUInteger cBytes=[code lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    const NSUInteger tBytes=[text lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    const NSUInteger pBytes=[peer lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    BOOL trace=[code isEqualToString:@"file_trace"];
    BOOL overflow=NO;
    [self.admission lock];
    if(self.admissionClosed||generation!=self.subscription.generation){[self.admission unlock];return;}
    if(trace&&(cBytes+tBytes+pBytes>4096)){if(self.traceDiscarded!=UINT64_MAX)++self.traceDiscarded;[self.admission unlock];return;}
    if(trace&&(self.pendingCount>=32||self.pendingBytes+cBytes+tBytes>262144)){if(self.traceDiscarded!=UINT64_MAX)++self.traceDiscarded;[self.admission unlock];return;}
    if(cBytes>65536||tBytes>65536||pBytes>65536||cBytes+tBytes+pBytes>65536||self.pendingCount>=128||self.pendingBytes+cBytes+tBytes+pBytes>1024*1024){
        self.admissionClosed=YES;overflow=YES;
    } else {++self.pendingCount;self.pendingBytes+=cBytes+tBytes+pBytes;}
    [self.admission unlock];
    if(overflow){
        // At most one terminal block in addition to the bounded admitted work.
        dispatch_async(coreQueue(),^{ @autoreleasepool { @try {
            if(self.closed||self.generation!=generation)return;
            [self close];self.terminal=LT_IC_LIMIT;
            [self append:LT_IC_DIAGNOSTIC code:@"event_overflow" text:@"" peer:@"" status:LT_IC_LIMIT metadata:nil];
        } @catch(NSException *error){(void)error;[self close];self.terminal=LT_IC_ERROR;} } });
        return;
    }
    const NSUInteger reserved=cBytes+tBytes+pBytes;
    @try {
        NSString *c=[code copy],*t=[text copy],*p=[peer copy];
        void (^deliver)(void)=^{ @autoreleasepool { @try {
            if(self.closed||self.generation!=generation)return;
            NSString *payload=t;
            if(trace){
                [self.admission lock];uint64_t lost=self.traceDiscarded;[self.admission unlock];
                if(self.events.count>=64||self.eventBytes+tBytes>1024*1024){[self.admission lock];if(self.traceDiscarded!=UINT64_MAX)++self.traceDiscarded;[self.admission unlock];return;}
                NSMutableDictionary *value=[[NSJSONSerialization JSONObjectWithData:[t dataUsingEncoding:NSUTF8StringEncoding] options:NSJSONReadingMutableContainers error:NULL]mutableCopy];
                if(!value)return;value[@"facade_dropped"]=@(lost);NSData *json=[NSJSONSerialization dataWithJSONObject:value options:NSJSONWritingSortedKeys error:NULL];if(!json)return;payload=[[NSString alloc]initWithData:json encoding:NSUTF8StringEncoding];
            }
            if(![self append:kind code:c text:payload peer:p status:status metadata:nil]) {
                if(trace){[self.admission lock];if(self.traceDiscarded!=UINT64_MAX)++self.traceDiscarded;[self.admission unlock];return;}
                [self close];self.terminal=LT_IC_LIMIT;
                [self append:LT_IC_DIAGNOSTIC code:@"event_overflow" text:@"" peer:@"" status:LT_IC_LIMIT metadata:nil];
            }
        } @catch(NSException *error){(void)error;if(trace){[self.admission lock];if(self.traceDiscarded!=UINT64_MAX)++self.traceDiscarded;[self.admission unlock];}else {[self close];self.terminal=LT_IC_ERROR;}}
        @finally {[self.admission lock];--self.pendingCount;self.pendingBytes-=reserved;[self.admission unlock];} } };
        if(dispatch_get_specific(queueKey))deliver();else dispatch_async(coreQueue(),deliver);
    } @catch(NSException *error){
        (void)error;[self.admission lock];--self.pendingCount;self.pendingBytes-=reserved;[self.admission unlock];
        if(trace){[self.admission lock];if(self.traceDiscarded!=UINT64_MAX)++self.traceDiscarded;[self.admission unlock];return;}
        // One bounded terminal notification; never recurse on allocation failure.
        [self.admission lock];BOOL notify=!self.admissionClosed;self.admissionClosed=YES;[self.admission unlock];
        if(notify)dispatch_async(coreQueue(),^{ @autoreleasepool { @try {
            if(self.closed||self.generation!=generation)return;
            [self close];self.terminal=LT_IC_ERROR;
            [self append:LT_IC_DIAGNOSTIC code:@"callback_copy_failed" text:@"" peer:@"" status:LT_IC_ERROR metadata:nil];
        }@catch(NSException *failure){(void)failure;[self close];self.terminal=LT_IC_ERROR;} } });
    }
}
@end
@implementation LTIPSubscription
- (instancetype)initWithOwner:(LTIPFacade *)owner generation:(uint64_t)generation {
    self=[super init];if(self){_owner=owner;_generation=generation;}return self;
}
- (BOOL)coreNetworkReady { return NO; }
- (NSString *)coreHostName { return @"LanTrans"; }
- (uint32_t)coreIPv4Address { return 0; }
- (void)coreReport:(NSString *)code text:(NSString *)text {
    [self.owner receiveCode:code text:text peer:@"" kind:[code isEqualToString:@"network_not_ready"]?LT_IC_BLOCKED:LT_IC_DIAGNOSTIC status:LT_IC_NOT_READY generation:self.generation];
}
- (void)coreFileEvent:(NSDictionary *)event peer:(NSString *)peer {
 NSData *json=[NSJSONSerialization dataWithJSONObject:event options:0 error:NULL];
 if(!json)return;
 [self.owner receiveCode:@"file_event" text:[[NSString alloc]initWithData:json encoding:NSUTF8StringEncoding] peer:peer kind:LT_IC_FILE_EVENT status:LT_IC_OK generation:self.generation];
}
- (void)coreChatStatus:(NSString *)code peer:(NSString *)peer packet:(uint32_t)packet {
    [self.owner receiveCode:code text:[NSString stringWithFormat:@"%u",packet] peer:peer kind:LT_IC_DIAGNOSTIC status:LT_IC_OK generation:self.generation];
}
- (void)coreAuthenticatedText:(NSString *)text peer:(NSString *)peer {
    [self.owner receiveCode:@"chat_authenticated" text:text peer:peer kind:LT_IC_MESSAGE status:LT_IC_OK generation:self.generation];
}
- (void)coreReceivedMessage:(RecvMessage *)message {
    [self.owner receiveCode:@"upstream_message_unverified" text:message.message?:@"" peer:message.fromUser.logOnName?:@"" kind:LT_IC_MESSAGE status:LT_IC_NOT_READY generation:self.generation];
}
@end
static LTIPFacade *owner(LT_IPCore *core) { return (__bridge LTIPFacade *)core; }
int32_t LT_ICCreate(LT_IPCore **out) {
    if(!out)return LT_IC_ARGUMENT;*out=NULL;
    return run(^int32_t{
        LTIPFacade *host=[LTIPFacade new];host.events=[NSMutableArray new];host.engine=[MessageCenter new];
        host.generation=1;host.nextSequence=1;host.nextFileTransfer=1;host.admission=[NSLock new];
        host.subscription=[[LTIPSubscription alloc]initWithOwner:host generation:host.generation];
        host.engine.lt_host=host.subscription;
        host.runtime=[[LTIPRuntime alloc]initWithHost:host.subscription generation:host.generation];
        host.engine.lt_runtime=host.runtime;
        host.config=[Config new];host.users=[UserManager new];
        [host.engine lt_bindContext:host.config users:host.users];
        LTIPSubscription *ticket=host.subscription;
        host.users.lt_usersChanged=^{[ticket coreReport:@"users_changed" text:@""];};
        if(!host.engine||!host.events)return LT_IC_ERROR;
        *out=(__bridge_retained LT_IPCore *)host;return LT_IC_OK;
    });
}
void LT_ICFree(LT_IPCore *core) {
    if(!core)return;
    (void)run(^int32_t{LTIPFacade *host=CFBridgingRelease(core);[host close];return LT_IC_OK;});
}
static int32_t prepare(LTIPFacade *host,const uint8_t *testPath,uint32_t testLength) {
    if(host.closed)return LT_IC_NOT_READY;
    if(host.providers)return LT_IC_OK;
    if(preparedOwner && preparedOwner!=host)return LT_IC_BUSY;
    if(host.events.count>=128)return LT_IC_LIMIT;
    preparedOwner=host;LT_ICProviders *value=NULL;int32_t result;const char *reason=NULL;
#ifdef LANTRANS_IPCORE_TESTING
    result=testPath?LT_ICProvidersCreateTest(testPath,testLength,&value,&reason):LT_ICProvidersCreate(&value,&reason);
#else
    (void)testPath;(void)testLength;result=LT_ICProvidersCreate(&value,&reason);
#endif
    if(result!=LT_IC_OK){
        preparedOwner=nil;
        if(result!=LT_IC_NOT_READY)[host append:LT_IC_DIAGNOSTIC code:@"provider_prepare_failed" text:[NSString stringWithUTF8String:reason?:"providers_failed"] peer:@"" status:result metadata:nil];
        return result;
    }
    @try {
        NSData *identity=[NSData dataWithBytes:LT_ICProvidersIdentity(value) length:68];
        [host.engine lt_bindIdentity:identity];
        if(![[host.engine lt_identity] isEqualToData:identity]){LT_ICProvidersFree(value);preparedOwner=nil;return LT_IC_ERROR;}
        host.providers=value; value=NULL;
        host.chatLane=[[LTIPPeerDirectory alloc]initWithProviders:host.providers host:host.subscription];
        host.engine.lt_chatLane=host.chatLane;
        [host.chatLane setDisplayName:host.config.userName];
        [host.chatLane setAway:host.away];
        if(!host.chatLane){[host close];return LT_IC_ERROR;}
        if(![host append:LT_IC_PREPARED code:@"providers_ready" text:@"" peer:@"" status:0 metadata:nil]){[host close];return LT_IC_LIMIT;}
        host.state=LT_IC_STATE_PREPARED;return LT_IC_OK;
    } @catch(NSException *error) { (void)error; LT_ICProvidersFree(value);[host close];return LT_IC_ERROR; }
}
int32_t LT_ICPrepare(LT_IPCore *core) { if(!core)return LT_IC_ARGUMENT;return run(^int32_t{return prepare(owner(core),NULL,0);}); }
int32_t LT_ICCopyIdentity(LT_IPCore *core,uint8_t *output,uint32_t capacity,uint32_t *length) {
    if(length)*length=0;if(output&&capacity)memset(output,0,MIN(capacity,68));
    if(!core||!length||(!output&&capacity))return LT_IC_ARGUMENT;
    int32_t result=run(^int32_t{
        if(owner(core).closed||!owner(core).providers)return LT_IC_NOT_READY;
        *length=68;if(capacity<68)return LT_IC_BUFFER;
        NSData *identity=[owner(core).engine lt_identity];if(identity.length!=68){*length=0;return LT_IC_ERROR;}
        memcpy(output,identity.bytes,68);return LT_IC_OK;
    });
    if(result!=LT_IC_OK && result!=LT_IC_BUFFER){*length=0;if(output&&capacity)memset(output,0,MIN(capacity,68));}
    return result;
}
int32_t LT_ICCopyPublicKey(LT_IPCore *core,uint8_t *output,uint32_t capacity,uint32_t *length) {
    if(length)*length=0;
    if(!core||!length||(!output&&capacity))return LT_IC_ARGUMENT;
    int32_t result=run(^int32_t{if(owner(core).closed||!owner(core).providers)return LT_IC_NOT_READY;return [owner(core).chatLane copyPublicKey:output capacity:capacity length:length];});
    if(result!=LT_IC_OK && result!=LT_IC_BUFFER){*length=0;}
    return result;
}
int32_t LT_ICSetProfile(LT_IPCore *core,const uint8_t *name,uint32_t length) {
    if(!core||!name||!length||length>256||memchr(name,0,length))return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;
        NSString *value=[[NSString alloc]initWithBytes:name length:length encoding:NSUTF8StringEncoding];
        if(!value || [value rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location!=NSNotFound)return LT_IC_ARGUMENT;
        host.config.userName=value;[host.chatLane setDisplayName:value];return LT_IC_OK;
    });
}
int32_t LT_ICCopyEntryProfile(LT_IPCore *core,uint8_t *output,uint32_t capacity,uint32_t *length) {
    if(length)*length=0;if(!core||!length||(!output&&capacity))return LT_IC_ARGUMENT;
    int32_t result=run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;
        NSData *bytes=[host.engine makeEntryMessageData];if(!bytes||bytes.length>65536)return LT_IC_ERROR;
        *length=(uint32_t)bytes.length;if(capacity<bytes.length)return LT_IC_BUFFER;
        if(bytes.length)memcpy(output,bytes.bytes,bytes.length);return LT_IC_OK;
    });
    if(result!=LT_IC_OK&&result!=LT_IC_BUFFER)*length=0;return result;
}
static void copyOffer(NSDictionary *r,LT_ICPeerOffer *out) {
    LT_ICPeerOffer result={0};result.struct_size=sizeof(result);result.known=[r[@"known"]unsignedIntValue];result.ticket=[r[@"ticket"]unsignedLongLongValue];
    result.port=[r[@"port"]unsignedShortValue];result.configured=r[@"lane"]?1:0;
    memcpy(result.ipv4,[r[@"address"]bytes],4);if([r[@"peer"]length]==68)memcpy(result.peer,[r[@"peer"]bytes],68);memcpy(result.fingerprint,[r[@"fingerprint"]bytes],64);*out=result;
}
int32_t LT_ICOfferPeer(LT_IPCore *core,const uint8_t *peer,uint32_t pn,const uint8_t *der,uint32_t dn,const uint8_t *address,uint32_t an,uint16_t port,LT_ICPeerOffer *out) {
    if(out)memset(out,0,sizeof(*out));
    if(!core||!peer||pn!=68||!der||!dn||dn>4096||!address||an!=4||!out)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;
        LT_DEndpoint endpoint={0};memcpy(endpoint.address,address,4);endpoint.port=port;NSDictionary *snapshot=nil;
        int32_t status=[host.chatLane offerPeer:[NSData dataWithBytes:peer length:pn] key:[NSData dataWithBytes:der length:dn] endpoint:endpoint snapshot:&snapshot];
        if(!status)copyOffer(snapshot,out);return status;
    });
}
int32_t LT_ICPeerAt(LT_IPCore *core,uint32_t index,LT_ICPeerOffer *out) {
    if(out)memset(out,0,sizeof(*out));if(!core||!out)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;NSArray *rows=[host.chatLane snapshots];if(index>=rows.count)return LT_IC_EMPTY;copyOffer(rows[index],out);return LT_IC_OK;});
}
int32_t LT_ICPeerCounts(LT_IPCore *core,uint32_t *pending,uint32_t *configured) {
    if(pending)*pending=0;if(configured)*configured=0;if(!core||!pending||!configured)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;for(NSDictionary *r in [host.chatLane snapshots]){if(r[@"lane"])++*configured;else ++*pending;}return LT_IC_OK;});
}
int32_t LT_ICConfirmPeer(LT_IPCore *core,const uint8_t *peer,uint32_t pn,uint64_t ticket,const uint8_t *fingerprint,uint32_t fn) {
    if(!core||!peer||pn!=68||!fingerprint||fn!=64||!ticket)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;return [host.chatLane confirmPeer:[NSData dataWithBytes:peer length:pn] ticket:ticket fingerprint:[NSData dataWithBytes:fingerprint length:fn]];});
}
int32_t LT_ICSendTextTo(LT_IPCore *core,const uint8_t *peer,uint32_t pn,const uint8_t *text,uint32_t length) {
    if(!core||!peer||pn!=68||(!text&&length)||length>16384)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;return [host.chatLane sendToPeer:[NSData dataWithBytes:peer length:pn] text:[NSData dataWithBytes:text length:length]];});
}
int32_t LT_ICSendTextTracked(LT_IPCore *core,const uint8_t *peer,uint32_t pn,const uint8_t *text,uint32_t length,uint32_t *packet){
    if(packet)*packet=0;if(!core||!packet||!peer||pn!=68||(!text&&length)||length>16384)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;
        return [host.chatLane sendToPeer:[NSData dataWithBytes:peer length:pn] text:[NSData dataWithBytes:text length:length] packet:packet];});
}
// coreQueue only. Registered work never synchronously calls back to coreQueue.
static int32_t startTransport(LTIPFacade *host,uint32_t address,uint16_t port) {
    if(host.closed)return LT_IC_NOT_READY;
    if(host.state==LT_IC_STATE_RUNNING||host.engine.udpSocket!=-1)return LT_IC_BUSY;
    if(host.events.count>=128)return LT_IC_LIMIT;
    if(!host.providers){host.lastStartError=LT_IC_NOT_READY;
        [host append:LT_IC_BLOCKED code:@"network_not_ready" text:@"" peer:@"" status:LT_IC_NOT_READY metadata:nil];return LT_IC_NOT_READY;}
    host.state=LT_IC_STATE_STARTING;
    uint16_t bound=0;int32_t status=LT_IC_ERROR;
    @try {
        status=[host.engine lt_bindUDPAddress:address port:port boundPort:&bound];
        if(status!=LT_IC_OK){host.state=LT_IC_STATE_PREPARED;host.lastStartError=status;
            [host append:LT_IC_DIAGNOSTIC code:@"listener_bind_failed" text:@"" peer:@"" status:status metadata:nil];return status;}
        if(![host.engine lt_beginPump]||![host.engine lt_startWorker:@selector(udpServerThread:) withObject:nil]){
            status=LT_IC_ERROR;
        } else {
#ifdef LANTRANS_IPCORE_TESTING
            NSArray *targets=host.testAnnouncementTargets?:@[];BOOL refresh=NO;
#else
            NSArray *targets=LTIPBroadcastEndpoints();BOOL refresh=YES;
#endif
            if(!targets||[host.chatLane startAnnouncements:targets refreshInterfaces:refresh]!=LT_IC_OK)status=LT_IC_ERROR;
            else if([host append:LT_IC_DIAGNOSTIC code:@"transport_running" text:@"" peer:@"" status:LT_IC_OK metadata:nil]) {
            host.boundPort=bound;host.lastStartError=LT_IC_OK;host.state=LT_IC_STATE_RUNNING;return LT_IC_OK;
        } else status=LT_IC_LIMIT;
        }
    } @catch(NSException *error){(void)error;status=LT_IC_ERROR;}
    // Runtime registration may already have published work. Only the Stop barrier
    // can safely release fd/directory/Store; a partially started handle is terminal.
    [host close];host.lastStartError=status;
    [host append:LT_IC_DIAGNOSTIC code:@"transport_start_failed" text:@"" peer:@"" status:status metadata:nil];
    return status;
}
int32_t LT_ICStart(LT_IPCore *core) {
    if(!core)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);
#ifdef LANTRANS_IPCORE_TESTING
        // Test archive cannot bind a production listener through this entry.
        if(!host.testStartEnabled){
            if(host.closed)return LT_IC_NOT_READY;if(host.events.count>=128)return LT_IC_LIMIT;
            [host append:LT_IC_BLOCKED code:@"network_not_ready" text:@"" peer:@"" status:LT_IC_NOT_READY metadata:nil];return LT_IC_NOT_READY;
        }
        return startTransport(host,htonl(INADDR_LOOPBACK),host.testStartPort);
#else
        return startTransport(host,htonl(INADDR_ANY),2425);
#endif
    });
}
static int32_t enableFiles(LTIPFacade *h,NSData *peer){
 if(h.closed||h.state!=LT_IC_STATE_RUNNING)return LT_IC_NOT_READY;
 if(h.engine.tcpSocket!=-1||h.filePeer)return LT_IC_BUSY;
 uint16_t port=0;
#ifdef LANTRANS_IPCORE_TESTING
 uint32_t address=htonl(INADDR_LOOPBACK);
#else
 uint32_t address=htonl(INADDR_ANY);
#endif
 int32_t result=[h.engine lt_bindTCPAddress:address port:h.boundPort boundPort:&port];if(result)return result;
 result=[h.chatLane enableFiles:peer udp:h.engine.udpSocket listener:h.engine.tcpSocket generation:h.generation];
 if(result){close(h.engine.tcpSocket);h.engine.tcpSocket=-1;}else h.filePeer=peer;
 return result;
}
int32_t LT_ICGetPeerFileCapabilities(LT_IPCore *core,uint64_t generation,const uint8_t *peer,uint32_t length,LT_ICPeerFileCapabilities *out){
 if(out)memset(out,0,sizeof(*out));if(!core||!out||!peer||length!=68)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||h.state!=LT_IC_STATE_RUNNING||generation!=h.generation)return LT_IC_NOT_READY;
  NSDictionary *row=[h.chatLane fileCapabilities:[NSData dataWithBytes:peer length:length]];if(!row)return LT_IC_NOT_READY;
  out->struct_size=sizeof(*out);out->generation=h.generation;out->ticket=[row[@"ticket"]unsignedLongLongValue];out->revision=[row[@"revision"]unsignedLongLongValue];
  out->options=[row[@"options"]unsignedIntValue];out->crypto=[row[@"crypto"]unsignedIntValue];out->flags=[row[@"flags"]unsignedIntValue];
  memcpy(out->ipv4,[row[@"address"]bytes],4);out->port=[row[@"port"]unsignedShortValue];return LT_IC_OK;
 });
}
int32_t LT_ICFilesPrepare(LT_IPCore *core,uint64_t generation,const uint8_t *peer,uint32_t length,LT_ICFileContext *out){
 if(out)memset(out,0,sizeof(*out));if(!core||!out||!peer||length!=68)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||h.state!=LT_IC_STATE_RUNNING||generation!=h.generation)return LT_IC_NOT_READY;
  NSData *identity=[NSData dataWithBytes:peer length:length];
  // Directory stops/joins revoked workers before Facade closes the borrowed fd.
  if(h.filesChecked&&![h.chatLane fileContext:h.filePeer]){
   if(!h.inboxEnabled){if(h.engine.tcpSocket>=0)close(h.engine.tcpSocket);h.engine.tcpSocket=-1;}h.filePeer=nil;h.filesChecked=NO;
  }
  out->struct_size=sizeof(*out);out->generation=h.generation;out->error=LT_IC_NOT_READY;
  NSDictionary *caps=[h.chatLane fileCapabilities:identity];
  if(!caps||!([caps[@"revision"]unsignedLongLongValue])||([caps[@"flags"]unsignedIntValue]&23)!=23)return LT_IC_OK;
  out->ticket=[caps[@"ticket"]unsignedLongLongValue];out->revision=[caps[@"revision"]unsignedLongLongValue];
  NSDictionary *current=h.filesChecked&&[h.filePeer isEqual:identity]?[h.chatLane fileContext:identity]:nil;
  if(!current){
   if(h.filePeer||(!h.inboxEnabled&&h.engine.tcpSocket!=-1)){out->state=2;out->error=LT_IC_BUSY;return LT_IC_OK;}
   uint16_t port=0;
#ifdef LANTRANS_IPCORE_TESTING
   uint32_t address=htonl(INADDR_LOOPBACK);
#else
   uint32_t address=htonl(INADDR_ANY);
#endif
   int32_t result=h.inboxEnabled?LT_IC_OK:[h.engine lt_bindTCPAddress:address port:h.boundPort boundPort:&port];
   if(!result){result=[h.chatLane enableFilesChecked:identity ticket:out->ticket revision:out->revision udp:h.engine.udpSocket listener:h.engine.tcpSocket generation:h.generation];
    if(result){if(!h.inboxEnabled){close(h.engine.tcpSocket);h.engine.tcpSocket=-1;}}
    else {h.filePeer=identity;h.filesChecked=YES;current=[h.chatLane fileContext:identity];}}
   if(result){out->state=2;out->error=result;return LT_IC_OK;}
  }
  if(current){out->state=1;out->error=LT_IC_OK;out->ticket=[current[@"ticket"]unsignedLongLongValue];out->revision=[current[@"revision"]unsignedLongLongValue];out->context=[current[@"context"]unsignedLongLongValue];}
  return LT_IC_OK;
 });
}
int32_t LT_ICFileCommandInContext(LT_IPCore *core,const LT_ICFileContext *expected,const uint8_t *peer,uint32_t pn,uint32_t operation,uint64_t transfer,const uint8_t *path,uint32_t length,uint64_t *out){
 if(out)*out=0;
 if(!core||!expected||!out||!peer||pn!=68||operation<1||operation>5||(!path&&length)||length>4096||(length&&memchr(path,0,length)))return LT_IC_ARGUMENT;
 if(((operation<=2||operation==5)&&!length)||((operation==3||operation==4)&&length)||((operation==1||operation==5)&&transfer)||((operation>=2&&operation<=4)&&!transfer))return LT_IC_ARGUMENT;
 LT_ICFileContext snapshot=*expected;
 if(snapshot.struct_size!=sizeof(snapshot)||snapshot.reserved)return LT_IC_ARGUMENT;
 if(snapshot.state!=1||snapshot.error||!snapshot.context||!snapshot.ticket||!snapshot.revision)return LT_IC_NOT_READY;
 return run(^int32_t{LTIPFacade *h=owner(core);NSData *identity=[NSData dataWithBytes:peer length:pn];
  if(h.closed||snapshot.generation!=h.generation||h.state!=LT_IC_STATE_RUNNING||!h.filesChecked||![h.filePeer isEqual:identity])return LT_IC_NOT_READY;
  NSData *value=[NSData dataWithBytes:path length:length];if(length&&![[NSString alloc]initWithData:value encoding:NSUTF8StringEncoding])return LT_IC_ARGUMENT;
  uint64_t id=transfer;if(operation==1||operation==5){if(h.nextFileTransfer>=(UINT64_C(1)<<63))return LT_IC_LIMIT;id=h.nextFileTransfer++;}
  int32_t result=[h.chatLane fileCommandChecked:operation transfer:id path:value peer:identity ticket:snapshot.ticket revision:snapshot.revision context:snapshot.context];if(!result)*out=id;return result;
 });
}
int32_t LT_ICFilesEnable(LT_IPCore *core,uint64_t generation,const uint8_t *peer,uint32_t length){
 if(!core||!peer||length!=68)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||generation!=h.generation)return LT_IC_NOT_READY;return enableFiles(h,[NSData dataWithBytes:peer length:length]);});
}
int32_t LT_ICFileCommand(LT_IPCore *core,uint64_t generation,const uint8_t *peer,uint32_t pn,uint32_t operation,uint64_t transfer,const uint8_t *path,uint32_t length,uint64_t *out){
 if(out)*out=0;
 if(!core||!out||!peer||pn!=68||operation<1||operation>5||(!path&&length)||length>4096||(length&&memchr(path,0,length)))return LT_IC_ARGUMENT;
 if(((operation<=2||operation==5)&&!length)||((operation==3||operation==4)&&length)||((operation==1||operation==5)&&transfer)||((operation>=2&&operation<=4)&&!transfer))return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);NSData *identity=[NSData dataWithBytes:peer length:pn];
  if(h.closed||generation!=h.generation||h.state!=LT_IC_STATE_RUNNING||![h.filePeer isEqual:identity])return LT_IC_NOT_READY;
  NSData *value=[NSData dataWithBytes:path length:length];if(length&&![[NSString alloc]initWithData:value encoding:NSUTF8StringEncoding])return LT_IC_ARGUMENT;
  uint64_t id=transfer;if(operation==1||operation==5){if(h.nextFileTransfer>=(UINT64_C(1)<<63))return LT_IC_LIMIT;id=h.nextFileTransfer++;}
  int32_t result=[h.chatLane fileCommand:operation transfer:id path:value];if(!result)*out=id;return result;
 });
}
int32_t LT_ICSetAway(LT_IPCore *core,uint32_t away){
    if(!core||away>1)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;host.away=away!=0;
        return host.chatLane?[host.chatLane setAway:host.away]:LT_IC_OK;});
}
int32_t LT_ICRefreshContacts(LT_IPCore *core){
 if(!core)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||!h.chatLane)return LT_IC_NOT_READY;return [h.chatLane refreshContacts];});
}
int32_t LT_ICSetVisible(LT_IPCore *core,uint32_t visible){
    if(!core||visible>1)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.chatLane)return LT_IC_NOT_READY;
        return [host.chatLane setVisible:visible!=0];});
}
int32_t LT_ICPresenceCount(LT_IPCore *core,uint32_t *out){
    if(out)*out=0;if(!core||!out)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;*out=(uint32_t)[host.chatLane presenceSnapshots].count;return LT_IC_OK;});
}
int32_t LT_ICPresenceAt(LT_IPCore *core,uint32_t index,LT_ICPresence *out){
    if(out)memset(out,0,sizeof(*out));if(!core||!out)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;NSArray *rows=[host.chatLane presenceSnapshots];if(index>=rows.count)return LT_IC_EMPTY;
        NSDictionary *r=rows[index];out->struct_size=sizeof(*out);out->flags=([r[@"online"]boolValue]?1:0)|(([r[@"options"]unsignedIntValue]&0x100)?2:0)|([r[@"configured"]boolValue]?4:0);out->options=[r[@"options"]unsignedIntValue];out->last_seen_ms=[r[@"seen"]unsignedLongLongValue];
        memcpy(out->ipv4,[r[@"address"]bytes],4);out->port=[r[@"port"]unsignedShortValue];memcpy(out->peer,[r[@"peer"]bytes],68);
        NSData *name=r[@"name"],*hostname=r[@"host"];out->name_length=(uint16_t)name.length;out->host_length=(uint16_t)hostname.length;
        if(name.length)memcpy(out->name,name.bytes,name.length);if(hostname.length)memcpy(out->host,hostname.bytes,hostname.length);return LT_IC_OK;});
}
int32_t LT_ICGetReceiveStats(LT_IPCore *core,LT_ICReceiveStats *out){
    if(out)memset(out,0,sizeof(*out));if(!core||!out)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;out->struct_size=sizeof(*out);[host.chatLane receiveAdmitted:&out->admitted dropped:&out->dropped];return LT_IC_OK;});
}
int32_t LT_ICGetState(LT_IPCore *core,LT_ICState *out) {
    if(out)memset(out,0,sizeof(*out));if(!core||!out)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);out->struct_size=sizeof(*out);out->state=host.state;
        out->last_start_error=host.lastStartError;out->bound_port=host.boundPort;out->generation=host.generation;return LT_IC_OK;});
}
int32_t LT_ICStop(LT_IPCore *core) {
    if(!core)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.state==LT_IC_STATE_STOPPED)return LT_IC_OK;
        if(!host.closed)[host close];
        [host.events removeAllObjects];host.eventBytes=0;
        host.state=LT_IC_STATE_STOPPED;host.terminal=LT_IC_ERROR;
        if(![host append:LT_IC_STOPPED code:@"stopped" text:@"" peer:@"" status:0 metadata:nil])return LT_IC_ERROR;
        host.terminal=0;return LT_IC_OK;
    });
}
int32_t LT_ICParseOffers(LT_IPCore *core,const uint8_t *bytes,uint32_t length) {
    if(!core||!bytes||!length||length>65536||memchr(bytes,0,length))return LT_IC_ARGUMENT;
    // Synchronous serial work copies input; no caller memory survives this call.
    return run(^int32_t{
        @try {
            NSData *input=[NSData dataWithBytes:bytes length:length];
            LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;
            NSString *text=[[NSString alloc]initWithData:input encoding:NSUTF8StringEncoding];if(!text)return LT_IC_ARGUMENT;
            NSUInteger expected=0;for(NSString *part in [text componentsSeparatedByString:@"\a"])if(part.length)++expected;
            if(!expected||expected>128||host.events.count+expected>128)return LT_IC_LIMIT;
            RecvMessage *message=[RecvMessage new];[host.engine parseReceivedAttachments:text to:message];
            NSArray *files=[(message.attachments?:@[])arrayByAddingObjectsFromArray:(message.clipboards?:@[])];
            if(files.count!=expected)return LT_IC_ARGUMENT;
            NSMutableArray *pending=[NSMutableArray new];NSUInteger bytesNeeded=0;
            for(RecvAttachment *file in files){
                NSData *name=[file.name dataUsingEncoding:NSUTF8StringEncoding];
                if(!name.length||name.length>1024||file.fileID<0||(uint64_t)file.fileID>UINT32_MAX)return LT_IC_ARGUMENT;
                bytesNeeded+=name.length;[pending addObject:@{@"name":file.name,@"size":@(file.size),@"id":@(file.fileID),@"type":@(file.type)}];
            }
            if(host.eventBytes+bytesNeeded>4*1024*1024||host.nextSequence>UINT64_MAX-files.count)return LT_IC_LIMIT;
            NSUInteger oldCount=host.events.count,oldBytes=host.eventBytes;uint64_t oldSequence=host.nextSequence;
            @try {for(NSDictionary *record in pending)if(![host append:LT_IC_OFFER code:@"" text:record[@"name"] peer:@"" status:0 metadata:record])@throw [NSException exceptionWithName:@"EventAllocation" reason:nil userInfo:nil];}
            @catch(NSException *error){(void)error;while(host.events.count>oldCount)[host.events removeLastObject];host.eventBytes=oldBytes;host.nextSequence=oldSequence;return LT_IC_ERROR;}
            return LT_IC_OK;
        }@catch(NSException *error){(void)error;return LT_IC_ARGUMENT;}
    });
}
int32_t LT_ICRead(LT_IPCore *core,LT_ICEvent *event,uint8_t *text,uint32_t capacity,uint32_t *length) {
    if(event)memset(event,0,sizeof(*event));if(length)*length=0;
    if(!core||!event||!length||(!text&&capacity))return LT_IC_ARGUMENT;
    int32_t result=run(^int32_t{
        LTIPFacade *host=owner(core);NSDictionary *record=host.events.firstObject;
        if(!record)return host.terminal?:LT_IC_EMPTY;
        if([record[@"kind"]unsignedIntValue]==LT_IC_MESSAGE)return LT_IC_NOT_READY; // V2 exposes peer/status.
        NSData *data=record[@"data"];*length=(uint32_t)data.length;if(capacity<data.length)return LT_IC_BUFFER;
        LT_ICEvent value={0};value.generation=[record[@"generation"]unsignedLongLongValue];value.kind=[record[@"kind"]unsignedIntValue];
        value.size=[record[@"size"]unsignedLongLongValue];value.file_id=[record[@"id"]unsignedIntValue];value.file_type=[record[@"type"]unsignedIntValue];value.text_length=(uint32_t)data.length;
        if(data.length)memcpy(text,data.bytes,data.length);*event=value;return LT_IC_OK;
    });
    if(result!=LT_IC_OK && result!=LT_IC_BUFFER){memset(event,0,sizeof(*event));*length=0;}
    return result;
}
static int32_t pop(LTIPFacade *host,uint64_t generation,uint64_t sequence,BOOL exact) {
    if(generation!=host.generation)return LT_IC_NOT_READY;
    NSDictionary *record=host.events.firstObject;if(!record)return host.terminal?:LT_IC_EMPTY;
    if(exact&&sequence!=[record[@"sequence"]unsignedLongLongValue])return LT_IC_NOT_READY;
    host.eventBytes-=[record[@"bytes"]unsignedIntegerValue];[host.events removeObjectAtIndex:0];return LT_IC_OK;
}
int32_t LT_ICPop(LT_IPCore *core,uint64_t generation){if(!core)return LT_IC_ARGUMENT;return run(^int32_t{return pop(owner(core),generation,0,NO);});}
int32_t LT_ICPop2(LT_IPCore *core,uint64_t generation,uint64_t sequence){if(!core)return LT_IC_ARGUMENT;return run(^int32_t{return pop(owner(core),generation,sequence,YES);});}
int32_t LT_ICRead2(LT_IPCore *core,LT_ICEvent2 *event,uint8_t *output,uint32_t capacity,uint32_t *length) {
    if(event)memset(event,0,sizeof(*event));if(length)*length=0;
    if(!core||!event||!length||(!output&&capacity))return LT_IC_ARGUMENT;
    int32_t result=run(^int32_t{
        LTIPFacade *host=owner(core);NSDictionary *record=host.events.firstObject;if(!record)return host.terminal?:LT_IC_EMPTY;
        NSData *c=record[@"code"],*t=record[@"text"],*p=record[@"peer"];
        *length=(uint32_t)(c.length+t.length+p.length);if(capacity<*length)return LT_IC_BUFFER;
        LT_ICEvent2 value={0};value.struct_size=sizeof(value);value.abi_version=2;
        value.generation=[record[@"generation"]unsignedLongLongValue];value.sequence=[record[@"sequence"]unsignedLongLongValue];value.size=[record[@"size"]unsignedLongLongValue];
        value.kind=[record[@"kind"]unsignedIntValue];value.file_id=[record[@"id"]unsignedIntValue];value.file_type=[record[@"type"]unsignedIntValue];value.status=[record[@"status"]intValue];
        value.code_length=(uint32_t)c.length;value.text_length=(uint32_t)t.length;value.peer_length=(uint32_t)p.length;
        if(c.length)memcpy(output,c.bytes,c.length);if(t.length)memcpy(output+c.length,t.bytes,t.length);if(p.length)memcpy(output+c.length+t.length,p.bytes,p.length);
        *event=value;return LT_IC_OK;
    });
    if(result!=LT_IC_OK && result!=LT_IC_BUFFER){memset(event,0,sizeof(*event));*length=0;}
    return result;
}
#ifdef LANTRANS_IPCORE_TESTING
int32_t LT_ICTestPrepare(LT_IPCore *core,const uint8_t *path,uint32_t length) {
    if(!core||!path||!length||length>4096||memchr(path,0,length))return LT_IC_ARGUMENT;
    return run(^int32_t{NSData *copy=[NSData dataWithBytes:path length:length];return prepare(owner(core),copy.bytes,(uint32_t)copy.length);});
}
int32_t LT_ICTestCallback(LT_IPCore *core,uint32_t delay,uint64_t generation,const uint8_t *text,uint32_t length) {
    if(!core||!text||length>65536||delay>1000)return LT_IC_ARGUMENT;
    NSString *value=[[NSString alloc]initWithBytes:text length:length encoding:NSUTF8StringEncoding];if(!value)return LT_IC_ARGUMENT;
    LTIPFacade *host=owner(core);
    void (^callback)(void)=^{[host receiveCode:@"provider_notice" text:value peer:@"" kind:LT_IC_DIAGNOSTIC status:0 generation:generation];atomic_fetch_add(&completedTestCallbacks,1);};
    if(delay)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)delay*NSEC_PER_MSEC),dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),callback);else callback();
    return LT_IC_OK;
}
int32_t LT_ICTestTrace(LT_IPCore *core){
 if(!core)return LT_IC_ARGUMENT;
 LTIPFacade *host=owner(core);[host receiveCode:@"file_trace" text:@"{\"category\":8}" peer:@"" kind:LT_IC_DIAGNOSTIC status:0 generation:host.generation];return LT_IC_OK;
}
int32_t LT_ICTestMessage(LT_IPCore *core,const uint8_t *text,uint32_t length) {
    if(!core||!text||length>65536)return LT_IC_ARGUMENT;
    NSString *value=[[NSString alloc]initWithBytes:text length:length encoding:NSUTF8StringEncoding];if(!value)return LT_IC_ARGUMENT;
    LTIPFacade *host=owner(core);RecvMessage *message=[RecvMessage new];message.message=value;
    struct sockaddr_in address={0};address.sin_family=AF_INET;
    message.fromUser=[UserInfo userWithHostName:@"LANTRANS-TEST" logOnName:[@"LT3-" stringByPaddingToLength:68 withString:@"a" startingAtIndex:0] address:&address];
    [host.subscription coreReceivedMessage:message];return LT_IC_OK;
}
void LT_ICTestPause(void){dispatch_suspend(coreQueue());}
void LT_ICTestResume(void){dispatch_resume(coreQueue());}
void LT_ICTestPending(LT_IPCore *core,uint32_t *count,uint32_t *bytes){
    LTIPFacade *host=owner(core);[host.admission lock];*count=(uint32_t)host.pendingCount;*bytes=(uint32_t)host.pendingBytes;[host.admission unlock];
}
int32_t LT_ICTestContext(LT_IPCore *core,uint32_t *count,uint32_t *globalBlocks){
    if(!core||!count||!globalBlocks)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;
        *count=(uint32_t)host.users.users.count;*globalBlocks=0;
        @try{(void)[Config sharedConfig];}@catch(NSException *e){(void)e;++*globalBlocks;}
        @try{(void)[UserManager sharedManager];}@catch(NSException *e){(void)e;++*globalBlocks;}
        @try{(void)[MessageCenter sharedCenter];}@catch(NSException *e){(void)e;++*globalBlocks;}
        @try{[host.config save];}@catch(NSException *e){(void)e;++*globalBlocks;}
        return LT_IC_OK;
    });
}
int32_t LT_ICTestAddUser(LT_IPCore *core){
    if(!core)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;
        struct sockaddr_in address={0};address.sin_family=AF_INET;
        UserInfo *user=[UserInfo userWithHostName:@"TEST" logOnName:@"TEST-ONLY" address:&address];
        [host.engine.lt_users appendUser:user];return LT_IC_OK;
    });
}
int32_t LT_ICTestOutput(LT_IPCore *core,LT_ICPeerOffer *peer,uint8_t *output,uint32_t capacity,uint32_t *length){
    if(peer)memset(peer,0,sizeof(*peer));if(length)*length=0;
    if(!core||!peer||!output||capacity!=60000||!length)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;if([host.engine lt_transportPumping])return LT_IC_BUSY;NSDictionary *record=[host.chatLane takeOutbound];if(!record)return LT_IC_EMPTY;NSData *packet=record[@"packet"];if(packet.length>capacity)return LT_IC_LIMIT;copyOffer(record[@"owner"],peer);memcpy(output,packet.bytes,packet.length);*length=(uint32_t)packet.length;return LT_IC_OK;});
}
int32_t LT_ICTestBindLoopback(LT_IPCore *core,uint16_t requested,uint16_t *port){
    if(port)*port=0;if(!core||!port)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;
        int32_t status=startTransport(host,htonl(INADDR_LOOPBACK),requested);
        if(status==LT_IC_OK)*port=host.boundPort;return status;
    });
}
int32_t LT_ICTestEnableFiles(LT_IPCore *core,const uint8_t *peer,uint32_t length){
 if(!core||!peer||length!=68)return LT_IC_ARGUMENT;
 return run(^int32_t{return enableFiles(owner(core),[NSData dataWithBytes:peer length:length]);});
}
int32_t LT_ICTestFileCommand(LT_IPCore *core,uint32_t operation,uint64_t transfer,const uint8_t *path,uint32_t length){
 if(!core||(!path&&length)||length>4096)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed)return LT_IC_NOT_READY;return [h.chatLane fileCommand:operation transfer:transfer path:[NSData dataWithBytes:path length:length]];});
}
int32_t LT_ICTestAnnouncementTarget(LT_IPCore *core,uint16_t port){
    if(!core||!port)return LT_IC_ARGUMENT;return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed)return LT_IC_NOT_READY;if(host.state==LT_IC_STATE_RUNNING)return LT_IC_BUSY;
        uint32_t address=htonl(INADDR_LOOPBACK);host.testAnnouncementTargets=@[@{@"address":[NSData dataWithBytes:&address length:4],@"port":@(port)}];return LT_IC_OK;});
}
int32_t LT_ICTestEnableStart(LT_IPCore *core,uint16_t requested,uint32_t exhaust){
    if(!core||exhaust>2)return LT_IC_ARGUMENT;
    return run(^int32_t{
        LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;
        if(host.state!=LT_IC_STATE_PREPARED||host.testStartEnabled)return LT_IC_BUSY;
        host.testStartEnabled=YES;host.testStartPort=requested;
        if(exhaust==1){for(unsigned i=0;i<64;i++)if(![host.runtime timerWithInterval:3600 repeats:NO userInfo:nil block:^(LTIPTimer *timer){(void)timer;}])return LT_IC_ERROR;}
        if(exhaust==2){LTIPRuntime *runtime=host.runtime;for(unsigned i=0;i<16;i++)if(![runtime startWorker:^{while(!runtime.isStopping)usleep(1000); }])return LT_IC_ERROR;}
        return LT_IC_OK;
    });
}
int32_t LT_ICTestStartLoopback(LT_IPCore *core,uint16_t *port){return LT_ICTestBindLoopback(core,0,port);}
int32_t LT_ICTestDatagram(LT_IPCore *core,const uint8_t *packet,uint32_t length,const uint8_t *address,uint32_t an,uint16_t port){
    if(!core||!packet||!length||length>60000||!address||an!=4)return LT_IC_ARGUMENT;
    return run(^int32_t{LTIPFacade *host=owner(core);if(host.closed||!host.providers)return LT_IC_NOT_READY;NSMutableData *bytes=[NSMutableData dataWithBytes:packet length:length];[bytes increaseLengthBy:1];struct sockaddr_in source={0};source.sin_family=AF_INET;source.sin_port=htons(port);memcpy(&source.sin_addr,address,4);[host.engine processReceiveMessageBuffer:bytes.mutableBytes length:length from:source];return LT_IC_OK;});
}
void LT_ICTestDrain(void){(void)run(^int32_t{return LT_IC_OK;});}
int32_t LT_ICTestDelayedSubscription(LT_IPCore *core,uint32_t delay){
    if(!core||delay>1000)return LT_IC_ARGUMENT;
    LTIPSubscription *subscription=owner(core).subscription;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)delay*NSEC_PER_MSEC),dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^{
        [subscription coreReport:@"old_subscription" text:@"must_not_arrive"];
        atomic_fetch_add(&completedTestCallbacks,1);
    });return LT_IC_OK;
}
uint64_t LT_ICTestCompleted(void){return atomic_load(&completedTestCallbacks);}
#endif

int32_t LT_ICInboxStart(LT_IPCore *core){
 if(!core)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||h.state!=LT_IC_STATE_RUNNING)return LT_IC_NOT_READY;if(h.inboxEnabled)return LT_IC_OK;
  if(h.engine.tcpSocket!=-1||h.filePeer)return LT_IC_BUSY;
#ifdef LANTRANS_IPCORE_TESTING
  uint32_t address=htonl(INADDR_LOOPBACK);
#else
  uint32_t address=htonl(INADDR_ANY);
#endif
  uint16_t port=0;int32_t result=[h.engine lt_bindTCPAddress:address port:h.boundPort boundPort:&port];if(result)return result;
  result=[h.chatLane startInboxUDP:h.engine.udpSocket generation:h.generation];
  if(result){close(h.engine.tcpSocket);h.engine.tcpSocket=-1;}else h.inboxEnabled=YES;return result;
 });
}
int32_t LT_ICInboxContext(LT_IPCore *core,uint64_t generation,const uint8_t *peer,uint32_t length,LT_ICFileContext *out){
 if(out)memset(out,0,sizeof(*out));if(!core||!peer||length!=68||!out)return LT_IC_ARGUMENT;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||!h.inboxEnabled||generation!=h.generation)return LT_IC_NOT_READY;
  NSDictionary *r=[h.chatLane inboxContext:[NSData dataWithBytes:peer length:length]];if(!r)return LT_IC_NOT_READY;
  out->struct_size=sizeof(*out);out->state=1;out->generation=h.generation;out->context=[r[@"context"]unsignedLongLongValue];out->ticket=[r[@"ticket"]unsignedLongLongValue];out->revision=[r[@"revision"]unsignedLongLongValue];return LT_IC_OK;});
}
int32_t LT_ICInboxCommand(LT_IPCore *core,const LT_ICFileContext *expected,const uint8_t *peer,uint32_t length,uint32_t operation,uint64_t transfer,const uint8_t *path,uint32_t n){
 if(!core||!expected||!peer||length!=68||operation<2||operation>4||!transfer||n>4096||(!path&&n)||(n&&memchr(path,0,n))||((operation==2)!=(n!=0)))return LT_IC_ARGUMENT;
 LT_ICFileContext saved=*expected;if(saved.struct_size!=sizeof(saved)||saved.reserved||saved.state!=1||saved.error||!saved.context||!saved.ticket||!saved.revision)return LT_IC_NOT_READY;
 return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||!h.inboxEnabled||saved.generation!=h.generation)return LT_IC_NOT_READY;
  NSData *value=[NSData dataWithBytes:path length:n];if(n&&![[NSString alloc]initWithData:value encoding:NSUTF8StringEncoding])return LT_IC_ARGUMENT;
  return [h.chatLane inboxCommand:operation transfer:transfer path:value peer:[NSData dataWithBytes:peer length:length] context:saved.context ticket:saved.ticket revision:saved.revision];});
}

int32_t LT_ICUnselectFiles(LT_IPCore *core){if(!core)return LT_IC_ARGUMENT;return run(^int32_t{LTIPFacade *h=owner(core);if(h.closed||!h.inboxEnabled)return LT_IC_NOT_READY;[h.chatLane stopFiles];h.filePeer=nil;h.filesChecked=NO;return LT_IC_OK;});}
