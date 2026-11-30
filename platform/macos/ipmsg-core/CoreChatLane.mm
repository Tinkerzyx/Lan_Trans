#import "CoreChatLane.h"
#import "LanTransIPCore.h"
#include "../../../shared/engine/WirePacket.h"
#include <memory>
#include <time.h>
#include <cstring>
static uint64_t nowMs(){struct timespec t{};clock_gettime(CLOCK_MONOTONIC,&t);return uint64_t(t.tv_sec)*1000+uint64_t(t.tv_nsec)/1000000;}
static int32_t mapped(int32_t status){return status==LT_C_OK?LT_IC_OK:status==LT_C_ARGUMENT?LT_IC_ARGUMENT:status==LT_C_LIMIT?LT_IC_LIMIT:LT_IC_ERROR;}
struct LaneChatDeleter { void operator()(LT_ICChat *p)const{LT_ICChatFree(p);} };
@interface LTIPChatLane () {
    dispatch_queue_t _queue;
    LT_ICProviders *_providers; // Borrowed until facade shuts workers + this lane.
    std::unique_ptr<LT_ICChat,LaneChatDeleter> _context;
    id<LTIPCoreHost> _host; // Immutable subscription, never the current facade.
    NSString *_peer;
    BOOL _closed;
    NSMutableArray<NSDictionary *> *_outbound;
    NSUInteger _bytes;
    uint64_t _rejectWindow;
    uint32_t _rejectCount;
}
@end
@implementation LTIPChatLane
- (instancetype)initWithProviders:(LT_ICProviders *)providers host:(id<LTIPCoreHost>)host {
    self=[super init];if(self){_providers=providers;_host=host;_outbound=[NSMutableArray new];
        _queue=dispatch_queue_create("LanTrans.upstream-chat-state",DISPATCH_QUEUE_SERIAL);
        dispatch_queue_set_specific(_queue,(__bridge void *)self,(__bridge void *)self,NULL);
    }return self;
}
- (int32_t)run:(int32_t (^)(void))work {
    __block int32_t status=LT_IC_ERROR;
    void (^body)(void)=^{@autoreleasepool{@try{status=work();}@catch(NSException *e){(void)e;[self closeOnLane];status=LT_IC_ERROR;}}};
    if(dispatch_get_specific((__bridge void *)self))body();else dispatch_sync(_queue,body);
    return status;
}
- (void)closeOnLane {_closed=YES;[_outbound removeAllObjects];_bytes=0;_context.reset();_providers=nullptr;}
- (BOOL)room:(NSUInteger)slots {
    if(_outbound.count+slots<=128 && _bytes+slots*60000<=4*1024*1024)return YES;
    [self closeOnLane];LTIPReport(_host,@"chat_output_limit",@"");return NO;
}
- (void)reportStatus:(NSString *)code packet:(uint32_t)packet {
    if([_host respondsToSelector:@selector(coreChatStatus:peer:packet:)])[_host coreChatStatus:code peer:_peer packet:packet];
    else LTIPReport(_host,code,[NSString stringWithFormat:@"%u",packet]);
}
- (int32_t)drain {
    LT_Chat *chat=LT_ICChatState(_context.get());LT_ChatEvent event{};uint32_t n=0;
    while(true){
        LT_ChatStats state{};
        if(LT_ChatStatus(chat,&state)!=LT_C_OK){[self closeOnLane];return LT_IC_ERROR;}
        if(!state.events)break;
        if(LT_ChatPeek(chat,&event,nullptr,0,&n)!=LT_C_OK){[self closeOnLane];return LT_IC_ERROR;}
        NSMutableData *data=[NSMutableData dataWithLength:n];
        if(LT_ChatPeek(chat,&event,(uint8_t *)data.mutableBytes,n,&n)!=LT_C_OK){[self closeOnLane];return LT_IC_ERROR;}
        if(event.kind==LT_CHAT_SEND){
            if(_outbound.count>=128 || _bytes+n>4*1024*1024){[self closeOnLane];return LT_IC_LIMIT;}
            BOOL message=n>=4&&!memcmp(data.bytes,"IP2:",4);uint64_t expires=nowMs()+10000;
            if(message && LT_ChatPendingUntil(chat,event.packet,&expires)!=LT_C_OK){LT_ChatConsume(chat);continue;}
            [_outbound addObject:@{@"packet":[data copy],@"expires":@(expires),@"message":@(message),@"id":@(event.packet)}];_bytes+=n;
        }else if(event.kind==LT_CHAT_INCOMING){
            NSString *text=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];
            if(!text){[self closeOnLane];return LT_IC_ERROR;}
            if(![_host respondsToSelector:@selector(coreAuthenticatedText:peer:)]){[self closeOnLane];return LT_IC_ERROR;}
            [_host coreAuthenticatedText:text peer:_peer];
        }else if(event.kind==LT_CHAT_DELIVERED)[self reportStatus:@"chat_delivered" packet:event.packet];
        else if(event.kind==LT_CHAT_FAILED)[self reportStatus:@"chat_timeout" packet:event.packet];
        if(LT_ChatConsume(chat)!=LT_C_OK){[self closeOnLane];return LT_IC_ERROR;}
    }
    return LT_IC_OK;
}
- (int32_t)configurePeer:(NSData *)token publicKey:(NSData *)der endpoint:(LT_DEndpoint)endpoint startPacket:(uint32_t)packet {
    // Validate lengths before crossing the fixed-width C boundary.
    if(token.length!=68||!der.length||der.length>4096)return LT_IC_ARGUMENT;
    NSData *p=[token copy],*key=[der copy];
    return [self run:^int32_t{
        if(self->_closed||!self->_providers)return LT_IC_NOT_READY;
        if(self->_context)return LT_IC_BUSY;
        LT_ICChat *context=nullptr;const uint8_t host[]="LanTrans-Mac";
        int32_t status=LT_ICProvidersCreateChat(self->_providers,(const uint8_t *)p.bytes,68,(const uint8_t *)key.bytes,(uint32_t)key.length,host,12,&endpoint,packet,nowMs(),&context);
        if(status)return status;
        self->_context.reset(context);self->_peer=[[NSString alloc]initWithData:p encoding:NSASCIIStringEncoding];return LT_IC_OK;
    }];
}
- (int32_t)sendText:(NSData *)text {uint32_t packet=0;return [self sendText:text packet:&packet];}
- (int32_t)sendText:(NSData *)text packet:(uint32_t *)out {
    if(!out)return LT_IC_ARGUMENT;*out=0;
    if(text.length>LT_CHAT_BODY)return LT_IC_ARGUMENT;NSData *copy=[text copy];
    return [self run:^int32_t{
        if(self->_closed||!self->_context)return LT_IC_NOT_READY;
        if(![self room:2])return LT_IC_LIMIT;
        uint32_t packet=0;auto status=LT_ChatSend(LT_ICChatState(self->_context.get()),(const uint8_t *)copy.bytes,(uint32_t)copy.length,nowMs(),&packet);
        if(status!=LT_C_OK)return mapped(status);int32_t result=[self drain];if(result==LT_IC_OK)*out=packet;return result;
    }];
}
- (BOOL)routePacket:(NSData *)packet address:(uint32_t)networkAddress port:(uint16_t)hostPort {
    if(!packet.length||packet.length>60000)return NO;
    NSData *copy=[packet copy];
    const BOOL ip2=copy.length>=4&&!memcmp(copy.bytes,"IP2:",4);
    LT_WirePacket receipt{};const BOOL ack=!ip2&&LT_WireParseV1((const uint8_t *)copy.bytes,(uint32_t)copy.length,&receipt)==0&&receipt.command==0x21;
    if(!ip2&&!ack)return NO;
    __block BOOL handled=ip2;
    (void)[self run:^int32_t{
        if(!ip2 && !self->_context)return LT_IC_NOT_READY;
        handled=YES;
        if(self->_closed||!self->_context){LTIPReport(self->_host,@"chat_not_ready",@"");return LT_IC_NOT_READY;}
        if(![self room:ip2?2:0])return LT_IC_LIMIT;
        LT_DEndpoint source{};memcpy(source.address,&networkAddress,4);source.port=hostPort;
        uint32_t outcome=0;
        int32_t status=LT_ChatReceiveEx(LT_ICChatState(self->_context.get()),(const uint8_t *)copy.bytes,(uint32_t)copy.length,&source,nowMs(),&outcome);
        if(status!=LT_C_OK){uint64_t now=nowMs();if(now-self->_rejectWindow>=1000){self->_rejectWindow=now;self->_rejectCount=0;}if(self->_rejectCount<8){++self->_rejectCount;LTIPReport(self->_host,@"chat_packet_rejected",@"");}return mapped(status);}
        return [self drain];
    }];return handled;
}
- (int32_t)tick {
    return [self run:^int32_t{
        if(self->_closed||!self->_context)return LT_IC_NOT_READY;
        LT_ChatStats state{};LT_ChatStatus(LT_ICChatState(self->_context.get()),&state);
        if(![self room:state.pending])return LT_IC_LIMIT;
        auto status=LT_ChatTick(LT_ICChatState(self->_context.get()),nowMs());return status==LT_C_OK?[self drain]:mapped(status);
    }];
}
- (BOOL)currentOnLane:(NSDictionary *)record {
    if(_closed||!_context||nowMs()>=[record[@"expires"]unsignedLongLongValue])return NO;
    if([record[@"message"]boolValue]){uint64_t until=0;return LT_ChatPendingUntil(LT_ICChatState(_context.get()),[record[@"id"]unsignedIntValue],&until)==LT_C_OK && nowMs()<until;}
    return YES;
}
- (BOOL)outboundCurrent:(NSDictionary *)record {
    __block BOOL valid=NO;(void)[self run:^int32_t{valid=[self currentOnLane:record];return LT_IC_OK;}];return valid;
}
- (NSDictionary *)takeOutboundRecord {
    __block NSDictionary *packet=nil;
    (void)[self run:^int32_t{while(self->_outbound.count){NSDictionary *r=self->_outbound.firstObject;self->_bytes-=[r[@"packet"]length];[self->_outbound removeObjectAtIndex:0];if([self currentOnLane:r]){packet=r;break;}}return LT_IC_OK;}];return packet;
}
- (NSData *)takeOutbound {return [self takeOutboundRecord][@"packet"];}
- (LT_ChatStats)stats {
    __block LT_ChatStats state{};(void)[self run:^int32_t{if(self->_context)LT_ChatStatus(LT_ICChatState(self->_context.get()),&state);return LT_IC_OK;}];return state;
}
- (void)outputCount:(NSUInteger *)count bytes:(NSUInteger *)bytes {
    (void)[self run:^int32_t{*count=self->_outbound.count;*bytes=self->_bytes;return LT_IC_OK;}];
}
- (void)stop {if(dispatch_get_specific((__bridge void *)self))[NSException raise:@"LTIPChatStopFromLane" format:@"Stop outside the state lane"];(void)[self run:^int32_t{[self closeOnLane];return LT_IC_OK;}];}
@end
