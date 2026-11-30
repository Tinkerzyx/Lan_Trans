#import <Cocoa/Cocoa.h>
#import "LanTransIPCore.h"
#import "MessageCenter.h"
#import "RecvMessage.h"
#import "RecvFile.h"
#import "RecvClipboard.h"
#include <string.h>
@interface MessageCenter (CoreParser)
- (void)parseReceivedAttachments:(NSString *)text to:(RecvMessage *)message;
@end
@interface LTIPFacade : NSObject <LTIPCoreHost>
@property(strong) MessageCenter *engine;
@property(assign) uint64_t generation;
@property(assign) BOOL closed;
@property(strong) NSMutableArray<NSDictionary *> *events;
@end
@implementation LTIPFacade
- (BOOL)coreNetworkReady { return NO; } // No production providers in E1.
- (NSString *)coreHostName { return @""; }
- (uint32_t)coreIPv4Address { return 0; }
- (void)coreReport:(NSString *)code text:(NSString *)text {
    if (!self.closed && self.events.count<128) [self.events addObject:@{
        @"kind":@([code isEqualToString:@"network_not_ready"]?LT_IC_BLOCKED:LT_IC_DIAGNOSTIC),
        @"data":[code dataUsingEncoding:NSUTF8StringEncoding],@"size":@0,@"id":@0,@"type":@0}];
    (void)text;
}
- (void)coreReceivedMessage:(RecvMessage *)message {
    // Reserved bridge path; never called by the public offline entry points.
    (void)message;
    [self coreReport:@"message_provider_not_ready" text:@""];
}
@end
static LTIPFacade *owner(LT_IPCore *core) { return (__bridge LTIPFacade *)core; }
int32_t LT_ICCreate(LT_IPCore **out) {
    if (!out) return LT_IC_ARGUMENT;
    *out=NULL;
    @autoreleasepool { @try {
        LTIPFacade *host=[LTIPFacade new]; host.events=[NSMutableArray new];
        host.engine=[MessageCenter new]; host.engine.lt_host=host; host.generation=1;
        if (!host.engine || !host.events) return LT_IC_ERROR;
        *out=(__bridge_retained LT_IPCore *)host; return LT_IC_OK;
    } @catch (NSException *error) { (void)error; return LT_IC_ERROR; } }
}
void LT_ICFree(LT_IPCore *core) {
    if (core) { @autoreleasepool { LTIPFacade *host=CFBridgingRelease(core); host.engine.lt_host=nil; } }
}
int32_t LT_ICStart(LT_IPCore *core) {
    if (!core) return LT_IC_ARGUMENT;
    @autoreleasepool { @try {
        if (owner(core).closed) return LT_IC_NOT_READY;
        if (owner(core).events.count>=128) return LT_IC_LIMIT;
        return [owner(core).engine startupServer]?LT_IC_OK:LT_IC_NOT_READY;
    } @catch (NSException *error) { (void)error; return LT_IC_ERROR; } }
}
int32_t LT_ICStop(LT_IPCore *core) {
    if (!core) return LT_IC_ARGUMENT;
    @autoreleasepool { @try {
        LTIPFacade *host=owner(core);
        if (host.closed) return LT_IC_OK;
        host.closed=YES; ++host.generation; host.engine.lt_host=nil;
        [host.events removeAllObjects];
        [host.events addObject:@{@"kind":@(LT_IC_STOPPED),@"data":[@"stopped" dataUsingEncoding:NSUTF8StringEncoding],@"size":@0,@"id":@0,@"type":@0}];
        return LT_IC_OK;
    } @catch (NSException *error) { (void)error; return LT_IC_ERROR; } }
}
int32_t LT_ICParseOffers(LT_IPCore *core,const uint8_t *bytes,uint32_t length) {
    if (!core || !bytes || !length || length>65536 || memchr(bytes,0,length)) return LT_IC_ARGUMENT;
    @autoreleasepool { @try {
        if (owner(core).closed) return LT_IC_NOT_READY;
        NSString *text=[[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
        if (!text) return LT_IC_ARGUMENT;
        NSUInteger expected=0;
        for (NSString *part in [text componentsSeparatedByString:@"\a"]) if (part.length) ++expected;
        if (!expected || expected>128 || owner(core).events.count+expected>128) return LT_IC_LIMIT;
        RecvMessage *message=[RecvMessage new];
        [owner(core).engine parseReceivedAttachments:text to:message];
        NSArray *attachments=[(message.attachments?:@[]) arrayByAddingObjectsFromArray:(message.clipboards?:@[])];
        if (attachments.count!=expected) return LT_IC_ARGUMENT;
        NSMutableArray *pending=[NSMutableArray new];
        for (RecvAttachment *file in attachments) {
            NSData *name=[file.name dataUsingEncoding:NSUTF8StringEncoding];
            if (!name.length || name.length>1024 || file.fileID<0 || (uint64_t)file.fileID>UINT32_MAX) return LT_IC_ARGUMENT;
            [pending addObject:@{@"kind":@(LT_IC_OFFER),@"data":name,@"size":@(file.size),@"id":@(file.fileID),@"type":@(file.type)}];
        }
        [owner(core).events addObjectsFromArray:pending]; return LT_IC_OK;
    } @catch (NSException *error) { (void)error; return LT_IC_ARGUMENT; } }
}
int32_t LT_ICRead(LT_IPCore *core,LT_ICEvent *event,uint8_t *text,uint32_t capacity,uint32_t *length) {
    if (event) memset(event,0,sizeof(*event));
    if (length) *length=0;
    if (!core || !event || !length || (!text && capacity)) return LT_IC_ARGUMENT;
    @autoreleasepool {
        NSDictionary *record=owner(core).events.firstObject;
        if (!record) return LT_IC_EMPTY;
        NSData *data=record[@"data"]; *length=(uint32_t)data.length;
        if (capacity<data.length) return LT_IC_BUFFER;
        event->generation=owner(core).generation;
        event->kind=[record[@"kind"] unsignedIntValue]; event->size=[record[@"size"] unsignedLongLongValue];
        event->file_id=[record[@"id"] unsignedIntValue]; event->file_type=[record[@"type"] unsignedIntValue];
        event->text_length=(uint32_t)data.length;
        if (data.length) memcpy(text,data.bytes,data.length);
        return LT_IC_OK;
    }
}
int32_t LT_ICPop(LT_IPCore *core,uint64_t generation) {
    if (!core) return LT_IC_ARGUMENT;
    @autoreleasepool {
        if (generation!=owner(core).generation) return LT_IC_NOT_READY;
        if (!owner(core).events.count) return LT_IC_EMPTY;
        [owner(core).events removeObjectAtIndex:0]; return LT_IC_OK;
    }
}
