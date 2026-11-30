#import "CorePeerDirectory.h"
#import "LanTransIPCore.h"
#include "../../../shared/engine/WirePacket.h"
#import <Security/Security.h>
#include <time.h>
#include <cstring>
#include <atomic>
static std::atomic<uint64_t> nextOfferTicket{1};
static uint64_t newOfferTicket(){
    uint64_t value=nextOfferTicket.load(std::memory_order_relaxed);
    while(value!=UINT64_MAX){if(nextOfferTicket.compare_exchange_weak(value,value+1,std::memory_order_relaxed))return value;}
    return 0;
}
static uint64_t peerNow(){struct timespec t{};clock_gettime(CLOCK_MONOTONIC,&t);return uint64_t(t.tv_sec)*1000+uint64_t(t.tv_nsec)/1000000;}
static NSData *addressBytes(LT_DEndpoint endpoint){return [NSData dataWithBytes:endpoint.address length:4];}
@interface LTIPPeerDirectory () {
    dispatch_queue_t _queue;
    LT_ICProviders *_providers;
    id<LTIPCoreHost> _host;
    NSMutableDictionary<NSData *,NSDictionary *> *_records;
    NSMutableArray<NSData *> *_order;
    NSUInteger _cursor;
    BOOL _closed;
}
@end
@implementation LTIPPeerDirectory
- (instancetype)initWithProviders:(LT_ICProviders *)providers host:(id<LTIPCoreHost>)host {
    self=[super init];if(self){_providers=providers;_host=host;_records=[NSMutableDictionary new];_order=[NSMutableArray new];
        _queue=dispatch_queue_create("LanTrans.upstream-peer-control",DISPATCH_QUEUE_SERIAL);
        dispatch_queue_set_specific(_queue,(__bridge void *)self,(__bridge void *)self,NULL);
    }return self;
}
- (int32_t)run:(int32_t (^)(void))work {
    __block int32_t result=LT_IC_ERROR;
    void (^body)(void)=^{@autoreleasepool{@try{result=work();}@catch(NSException *e){(void)e;[self closeOnQueue];result=LT_IC_ERROR;}}};
    if(dispatch_get_specific((__bridge void *)self))body();else dispatch_sync(_queue,body);return result;
}
- (void)closeOnQueue {
    _closed=YES;for(NSDictionary *record in _records.allValues)[record[@"lane"] stop];
    [_records removeAllObjects];[_order removeAllObjects];_providers=nullptr;
}
- (void)expire {
    uint64_t now=peerNow();for(NSData *peer in [_order copy]){
        NSDictionary *r=_records[peer];if(!r[@"lane"] && now-[r[@"created"] unsignedLongLongValue]>=120000){[_records removeObjectForKey:peer];[_order removeObject:peer];}
    }
}
- (NSUInteger)active {NSUInteger n=0;for(NSDictionary *r in _records.allValues)if(r[@"lane"])n++;return n;}
- (BOOL)room:(NSUInteger)slots {
    NSUInteger total=0,bytes=0;
    for(NSDictionary *r in _records.allValues){LTIPChatLane *lane=r[@"lane"];if(lane){NSUInteger n=0,b=0;[lane outputCount:&n bytes:&b];total+=n;bytes+=b;}}
    return total+slots<=128 && bytes+slots*60000<=4*1024*1024;
}
- (int32_t)offerPeer:(NSData *)peer key:(NSData *)key endpoint:(LT_DEndpoint)endpoint snapshot:(NSDictionary **)snapshot {
    if(snapshot)*snapshot=nil;
    if(!snapshot||peer.length!=68||!key.length||key.length>4096||!endpoint.port||!endpoint.address[0]||endpoint.address[0]>=224)return LT_IC_ARGUMENT;
    NSData *p=[peer copy],*der=[key copy],*ip=addressBytes(endpoint);
    __block NSDictionary *selected=nil;
    int32_t result=[self run:^int32_t{
        if(self->_closed)return LT_IC_NOT_READY;[self expire];
        uint8_t fingerprint[64];uint32_t known=0,n=0;
        int32_t status=LT_ICProvidersCheckPeer(self->_providers,(const uint8_t *)p.bytes,68,(const uint8_t *)der.bytes,(uint32_t)der.length,&known,fingerprint,64,&n);
        if(status)return status;
        NSDictionary *old=self->_records[p];
        BOOL same=old && [old[@"key"] isEqual:der] && [old[@"address"] isEqual:ip] && [old[@"port"] unsignedIntValue]==endpoint.port;
        if(old[@"lane"] && known!=1)return LT_IC_ERROR;
        if(old[@"lane"] && !same)return LT_IC_BUSY;
        for(NSData *other in self->_order)if(![other isEqual:p]){NSDictionary *r=self->_records[other];if([r[@"address"] isEqual:ip] && [r[@"port"] unsignedIntValue]==endpoint.port)return LT_IC_BUSY;}
        if(same){if([old[@"known"]unsignedIntValue]!=known){NSMutableDictionary *updated=[old mutableCopy];updated[@"known"]=@(known);old=[updated copy];self->_records[p]=old;}selected=old;return LT_IC_OK;}
        if(!old && self->_records.count>=32)return LT_IC_LIMIT;
        uint64_t ticket=newOfferTicket();if(!ticket)return LT_IC_LIMIT;
        NSDictionary *record=@{@"peer":p,@"key":der,@"address":ip,@"port":@(endpoint.port),@"fingerprint":[NSData dataWithBytes:fingerprint length:64],@"known":@(known),@"ticket":@(ticket),@"created":@(peerNow())};
        self->_records[p]=record;if(!old)[self->_order addObject:p];selected=record;return LT_IC_OK;
    }];
    if(result==LT_IC_OK)*snapshot=selected;return result;
}
- (int32_t)confirmPeer:(NSData *)peer ticket:(uint64_t)ticket fingerprint:(NSData *)fingerprint {
    if(peer.length!=68||fingerprint.length!=64||!ticket)return LT_IC_ARGUMENT;
    NSData *p=[peer copy],*fp=[fingerprint copy];
    return [self run:^int32_t{
        if(self->_closed)return LT_IC_NOT_READY;[self expire];NSDictionary *r=self->_records[p];
        if(!r||[r[@"ticket"] unsignedLongLongValue]!=ticket)return LT_IC_NOT_READY;
        if(![r[@"fingerprint"] isEqual:fp])return LT_IC_ARGUMENT;
        if(r[@"lane"])return LT_IC_OK;
        if([self active]>=8)return LT_IC_LIMIT;
        uint32_t start=0;for(unsigned i=0;i<4&&!start;i++){if(SecRandomCopyBytes(kSecRandomDefault,sizeof(start),(uint8_t *)&start)!=errSecSuccess)return LT_IC_ERROR;start&=INT32_MAX;}
        if(!start)return LT_IC_ERROR; // No time/default/randomness-failure fallback.
        NSData *der=r[@"key"];
        int32_t status=LT_ICProvidersConfirmPeer(self->_providers,(const uint8_t *)p.bytes,68,(const uint8_t *)der.bytes,(uint32_t)der.length,(const uint8_t *)fp.bytes,64);
        if(status)return status;
        LTIPChatLane *lane=[[LTIPChatLane alloc]initWithProviders:self->_providers host:self->_host];if(!lane)return LT_IC_ERROR;
        LT_DEndpoint endpoint{};memcpy(endpoint.address,[r[@"address"] bytes],4);endpoint.port=[r[@"port"] unsignedShortValue];
        status=[lane configurePeer:p publicKey:der endpoint:endpoint startPacket:start];if(status)return status;
        NSMutableDictionary *active=[r mutableCopy];active[@"lane"]=lane;active[@"known"]=@1;self->_records[p]=[active copy];return LT_IC_OK;
    }];
}
- (NSArray<NSDictionary *> *)snapshots {
    __block NSArray *rows=@[];(void)[self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;[self expire];NSMutableArray *copy=[NSMutableArray new];for(NSData *p in self->_order)[copy addObject:self->_records[p]];rows=[copy copy];return LT_IC_OK;}];return rows;
}
- (int32_t)sendToPeer:(NSData *)peer text:(NSData *)text {
    if(peer.length!=68||text.length>LT_CHAT_BODY)return LT_IC_ARGUMENT;NSData *p=[peer copy],*body=[text copy];
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;LTIPChatLane *lane=self->_records[p][@"lane"];if(!lane)return LT_IC_NOT_READY;if(![self room:2])return LT_IC_LIMIT;return [lane sendText:body];}];
}
- (BOOL)routePacket:(NSData *)packet address:(uint32_t)networkAddress port:(uint16_t)hostPort {
    if(!packet.length||packet.length>60000)return NO;NSData *data=[packet copy];BOOL ip2=data.length>=4&&!memcmp(data.bytes,"IP2:",4);
    LT_WirePacket frame{};BOOL ack=!ip2&&LT_WireParseV1((const uint8_t *)data.bytes,(uint32_t)data.length,&frame)==0&&frame.command==0x21;
    if(!ip2&&!ack)return NO;
    __block BOOL handled=ip2;NSData *address=[NSData dataWithBytes:&networkAddress length:4];
    (void)[self run:^int32_t{
        if(self->_closed)return LT_IC_NOT_READY;
        if(ack && [self active])handled=YES;
        for(NSDictionary *r in self->_records.allValues){LTIPChatLane *lane=r[@"lane"];if(lane && [r[@"address"] isEqual:address] && [r[@"port"] unsignedIntValue]==hostPort){
            handled=YES;if(![self room:ip2?2:0]){LTIPReport(self->_host,@"peer_output_backpressure",@"");return LT_IC_LIMIT;}
            [lane routePacket:data address:networkAddress port:hostPort];return LT_IC_OK;
        }}
        if(handled)LTIPReport(self->_host,@"peer_source_unknown",@"");return LT_IC_NOT_READY;
    }];return handled;
}
- (int32_t)tick {
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;[self expire];for(NSDictionary *r in self->_records.allValues){LTIPChatLane *lane=r[@"lane"];if(lane){if(![self room:lane.stats.pending])return LT_IC_LIMIT;int32_t result=[lane tick];if(result)return result;}}return LT_IC_OK;}];
}
- (NSDictionary *)takeOutbound {
    __block NSDictionary *result=nil;(void)[self run:^int32_t{
        if(self->_closed||!self->_order.count)return LT_IC_NOT_READY;
        for(NSUInteger i=0;i<self->_order.count;i++){NSUInteger at=(self->_cursor+i)%self->_order.count;NSDictionary *r=self->_records[self->_order[at]];NSData *packet=[r[@"lane"] takeOutbound];if(packet){self->_cursor=(at+1)%self->_order.count;result=@{@"packet":packet,@"owner":r};break;}}return LT_IC_OK;
    }];return result;
}
- (int32_t)copyPublicKey:(uint8_t *)output capacity:(uint32_t)capacity length:(uint32_t *)length {
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;return LT_ICProvidersPublicKey(self->_providers,output,capacity,length);}];
}
- (void)stop {
    if(dispatch_get_specific((__bridge void *)self))[NSException raise:@"LTIPDirectoryStopFromControl" format:@"Stop outside control callbacks"];
    (void)[self run:^int32_t{[self closeOnQueue];return LT_IC_OK;}];
}
@end
