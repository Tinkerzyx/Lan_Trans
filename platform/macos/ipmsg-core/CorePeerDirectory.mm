#import "CorePeerDirectory.h"
#import "LanTransIPCore.h"
#import "CoreListener.h"
#import "CoreFileLane.h"
#include <unistd.h>
#include "../../../shared/engine/WirePacket.h"
#include "../../../shared/engine/DiscoveryWire.h"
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
static std::atomic<uint64_t> nextFileContext{1};
static uint64_t allocateFileContext(){uint64_t n=nextFileContext.load();while(n!=UINT64_MAX){if(nextFileContext.compare_exchange_weak(n,n+1))return n;}return 0;}
static uint64_t peerNow(){struct timespec t{};clock_gettime(CLOCK_MONOTONIC,&t);return uint64_t(t.tv_sec)*1000+uint64_t(t.tv_nsec)/1000000;}
static NSData *addressBytes(LT_DEndpoint endpoint){return [NSData dataWithBytes:endpoint.address length:4];}
@interface LTIPPeerDirectory () {
    BOOL _preferFiles;
    NSUInteger _filePresenceBudget;
    LTIPFileLane *_files;
    NSMutableDictionary<NSData *,LTIPFileLane *> *_inbox;
    NSMutableDictionary<NSData *,NSDictionary *> *_held;
    BOOL _inboxReady;
    int _inboxUDP;
    uint64_t _inboxGeneration;
    NSUInteger _inboxCursor;
    NSData *_filePeer;
    BOOL _fileChecked;
    uint64_t _fileContext,_fileTicket,_fileRevision;
    dispatch_queue_t _queue;
    LT_ICProviders *_providers;
    id<LTIPCoreHost> _host;
    NSMutableDictionary<NSData *,NSDictionary *> *_records;
    NSMutableArray<NSData *> *_order;
    NSUInteger _cursor;
    BOOL _closed;
    NSMutableDictionary<NSData *,NSDictionary *> *_discovered;
    NSMutableArray<NSDictionary *> *_control;
    NSDictionary *_leased;
    NSString *_displayName;
    uint32_t _controlPacket;
    BOOL _preferControl;
    LT_Discovery *_presence;
    BOOL _away;
    BOOL _hidden;
    BOOL _announcing,_refreshInterfaces,_noticeSent,_presenceDirty,_rxWindowActive;
    NSArray<NSDictionary *> *_broadcasts;
    uint64_t _lastInterfaceRefresh,_lastPresenceNotice,_rxWindow,_rxAdmitted,_rxDropped;
    uint32_t _rxCount,_diagnostics;
    NSMutableDictionary<NSNumber *,NSNumber *> *_sources;

}
@end
@implementation LTIPPeerDirectory
- (instancetype)initWithProviders:(LT_ICProviders *)providers host:(id<LTIPCoreHost>)host {
    self=[super init];if(self){_providers=providers;_host=host;_inbox=[NSMutableDictionary new];_held=[NSMutableDictionary new];_records=[NSMutableDictionary new];_order=[NSMutableArray new];_discovered=[NSMutableDictionary new];_control=[NSMutableArray new];_displayName=@"LanTrans";_preferControl=YES;_sources=[NSMutableDictionary new];_broadcasts=@[];
        if(LT_DCreate(LT_ICProvidersIdentity(providers),68,[self clock],&_presence)!=LT_D_OK)return nil;
        _queue=dispatch_queue_create("LanTrans.upstream-peer-control",DISPATCH_QUEUE_SERIAL);
        dispatch_queue_set_specific(_queue,(__bridge void *)self,(__bridge void *)self,NULL);
    }return self;
}
- (int32_t)run:(int32_t (^)(void))work {
    __block int32_t result=LT_IC_ERROR;
    void (^body)(void)=^{@autoreleasepool{@try{result=work();}@catch(NSException *e){(void)e;[self closeOnQueue];result=LT_IC_ERROR;}}};
    if(dispatch_get_specific((__bridge void *)self))body();else dispatch_sync(_queue,body);return result;
}
- (void)dealloc { LT_DFree(_presence); }
- (uint64_t)clock {return peerNow();}
// The file bits describe a prepared file lane, never discovery alone. Drop
// queued presence on transitions so an old ready announcement cannot escape.
- (void)refreshFileAnnouncement {
    _filePresenceBudget=0;
    NSIndexSet *stale=[_control indexesOfObjectsPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){
        (void)i;(void)stop;NSData *data=r[@"packet"];LT_WirePacket f{};
        return LT_WireParseV1((const uint8_t *)data.bytes,(uint32_t)data.length,&f)==0&&(f.command&255)>=1&&(f.command&255)<=4;
    }];
    [_control removeObjectsAtIndexes:stale];
    if(_leased&&![_leased[@"file"]boolValue]){NSData *data=_leased[@"packet"];LT_WirePacket f{};
        if(LT_WireParseV1((const uint8_t *)data.bytes,(uint32_t)data.length,&f)==0&&(f.command&255)>=1&&(f.command&255)<=4)_leased=nil;}
    if(!_hidden&&_announcing&&_presence&&LT_DRefresh(_presence,[self clock])==LT_D_OK){
        NSUInteger prior=_control.count;[self drainPresenceActions];_filePresenceBudget=_control.count-prior;
    }
}
- (void)stopFilesOnQueue {BOOL ready=_files!=nil;if([_leased[@"file"]boolValue]&&(!_leased[@"fileLane"]||_leased[@"fileLane"]==_files))_leased=nil;[_files stop];_files=nil;_filePeer=nil;_fileChecked=NO;_fileContext=_fileTicket=_fileRevision=0;if(ready)[self refreshFileAnnouncement];}
- (void)closeOnQueue {
    _inboxReady=NO;
    for(LTIPFileLane *lane in _inbox.allValues)[lane stop];[_inbox removeAllObjects];[_held removeAllObjects];
    [self stopFilesOnQueue];
    _closed=YES;for(NSDictionary *record in _records.allValues)[record[@"lane"] stop];
    [_records removeAllObjects];[_order removeAllObjects];[_discovered removeAllObjects];[_control removeAllObjects];_leased=nil;_providers=nullptr;_announcing=NO;LT_DFree(_presence);_presence=nullptr;
}
- (void)expire {
    uint64_t now=[self clock];
    for(NSData *p in [_held.allKeys copy])if(now-[_held[p][@"time"]unsignedLongLongValue]>=120000)[_held removeObjectForKey:p];
    for(NSData *p in [_discovered.allKeys copy])if(!_records[p][@"lane"]&&now-[_discovered[p][@"seen"]unsignedLongLongValue]>=120000)[_discovered removeObjectForKey:p];
    for(NSData *peer in [_order copy]){
        NSDictionary *r=_records[peer];if(!r[@"lane"] && now-[r[@"created"] unsignedLongLongValue]>=120000){[_records removeObjectForKey:peer];[_order removeObject:peer];}
    }
}
- (BOOL)contactForPeer:(NSData *)peer output:(LT_DContact *)out {
    LT_DStats stats{};LT_DStatus(_presence,&stats);for(uint32_t i=0;i<stats.contacts;i++){
        LT_DContact c{};LT_DGet(_presence,i,&c);if(!memcmp(c.profile.token,peer.bytes,68)){*out=c;return YES;}}
    return NO;
}
- (BOOL)admitAddress:(uint32_t)address {
    uint64_t now=[self clock];
    if(!_rxWindowActive||now-_rxWindow>=1000){_rxWindowActive=YES;_rxWindow=now;_rxCount=0;_diagnostics=0;[_sources removeAllObjects];}
    NSNumber *key=@(address);uint32_t used=[_sources[key]unsignedIntValue];
    if(_rxCount>=200||used>=160||(!used&&_sources.count>=64)){
        if(_rxDropped!=UINT64_MAX)++_rxDropped;
        [self report:@"receive_rate_limited" text:@""];return NO;
    }
    ++_rxCount;_sources[key]=@(used+1);if(_rxAdmitted!=UINT64_MAX)++_rxAdmitted;return YES;
}
- (void)report:(NSString *)code text:(NSString *)text {
    (void)[self run:^int32_t{if(!self->_closed&&self->_diagnostics<8){++self->_diagnostics;LTIPReport(self->_host,code,text);}return LT_IC_OK;}];
}
- (void)noticePresence {
    uint64_t now=[self clock];if(_presenceDirty&&(!_noticeSent||now-_lastPresenceNotice>=1000)){
        _presenceDirty=NO;_noticeSent=YES;_lastPresenceNotice=now;LTIPReport(_host,@"presence_changed",@"");
    }
}
- (void)drainPresenceActionsWithMode:(uint32_t)overrideMode {
    LT_DAction action{};uint32_t n=0;
    while(LT_DDrain(_presence,&action,1,&n)==LT_D_OK&&n){
        if(_hidden)continue;
        NSArray *targets=action.broadcast?_broadcasts:@[@{@"address":addressBytes(action.endpoint),@"port":@(action.endpoint.port)}];
        for(NSDictionary *r in targets){LT_DEndpoint endpoint{};memcpy(endpoint.address,[r[@"address"]bytes],4);endpoint.port=[r[@"port"]unsignedShortValue];
            if(![self queueControl:0x03c00000|((overrideMode&&action.mode==1)?overrideMode:action.mode) body:_displayName peer:[NSData data] endpoint:endpoint]){[self report:@"discovery_output_backpressure" text:@""];break;}
        }
    }
}
- (void)drainPresenceActions {[self drainPresenceActionsWithMode:0];}
- (int32_t)startAnnouncements:(NSArray<NSDictionary *> *)targets refreshInterfaces:(BOOL)refresh {
    if(!targets||targets.count>16)return LT_IC_ARGUMENT;NSArray *copy=[[NSArray alloc]initWithArray:targets copyItems:YES];
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;if(self->_announcing)return LT_IC_BUSY;
        for(NSDictionary *r in copy)if([r[@"address"]length]!=4||![r[@"port"]unsignedShortValue])return LT_IC_ARGUMENT;
        self->_broadcasts=copy;self->_refreshInterfaces=refresh;self->_lastInterfaceRefresh=[self clock];self->_announcing=YES;
        if(LT_DRefresh(self->_presence,[self clock])!=LT_D_OK)return LT_IC_ERROR;[self drainPresenceActions];return LT_IC_OK;
    }];
}
- (NSArray<NSDictionary *> *)goodbyePackets {
    __block NSArray *out=@[];(void)[self run:^int32_t{if(self->_closed||!self->_announcing)return LT_IC_NOT_READY;
        self->_announcing=NO;NSMutableArray *targets=[self->_broadcasts mutableCopy];
        LT_DStats stats{};LT_DStatus(self->_presence,&stats);
        for(uint32_t i=0;i<stats.contacts&&targets.count<48;i++){LT_DContact c{};LT_DGet(self->_presence,i,&c);NSDictionary *r=@{@"address":addressBytes(c.profile.source),@"port":@(c.profile.source.port)};if(![targets containsObject:r])[targets addObject:r];}
        // Discard stale data/control, make only bounded EXIT frames for quiesced fd.
        [self->_control removeAllObjects];self->_leased=nil;NSMutableArray *packets=[NSMutableArray new];
        for(NSDictionary *r in targets){LT_DEndpoint endpoint{};memcpy(endpoint.address,[r[@"address"]bytes],4);endpoint.port=[r[@"port"]unsignedShortValue];
            if([self queueControl:0x03c00002 body:@"" peer:[NSData data] endpoint:endpoint]){[packets addObject:self->_control.lastObject];[self->_control removeLastObject];}}
        out=[packets copy];return LT_IC_OK;
    }];return out;
}
- (NSArray<NSDictionary *> *)presenceSnapshots {
    __block NSArray *out=@[];(void)[self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;
        LT_DStats stats{};LT_DStatus(self->_presence,&stats);NSMutableArray *rows=[NSMutableArray new];
        for(uint32_t i=0;i<stats.contacts;i++){LT_DContact c{};LT_DGet(self->_presence,i,&c);NSData *peer=[NSData dataWithBytes:c.profile.token length:68];
            [rows addObject:@{@"peer":peer,@"address":addressBytes(c.profile.source),@"port":@(c.profile.source.port),@"online":@(c.online),@"options":@(c.profile.options),@"seen":@(c.last_seen_ms),@"configured":@(self->_records[peer][@"lane"]!=nil),@"name":[NSData dataWithBytes:c.profile.name length:c.profile.name_length],@"host":[NSData dataWithBytes:c.profile.host length:c.profile.host_length]}];}
        out=[rows copy];return LT_IC_OK;
    }];return out;
}
- (void)receiveAdmitted:(uint64_t *)admitted dropped:(uint64_t *)dropped {
    (void)[self run:^int32_t{*admitted=self->_rxAdmitted;*dropped=self->_rxDropped;return LT_IC_OK;}];
}
- (NSUInteger)active {NSUInteger n=0;for(NSDictionary *r in _records.allValues)if(r[@"lane"])n++;return n;}
- (BOOL)room:(NSUInteger)slots {return [self room:slots lanes:0];}
- (BOOL)room:(NSUInteger)slots lanes:(NSUInteger)lanes {
    NSUInteger total=_control.count+(_leased?1:0),bytes=[_leased[@"packet"]length];
    for(NSDictionary *packet in _control)bytes+=[packet[@"packet"]length];
    for(NSDictionary *r in _records.allValues){LTIPChatLane *lane=r[@"lane"];if(lane){NSUInteger n=0,b=0;[lane outputCount:&n bytes:&b];total+=n;bytes+=b;}}
    total+=_inbox.count*64;bytes+=_inbox.count*1024*1024;
    if(_files){total+=64;bytes+=1024*1024;} // Reserve fixed bounded file queue; worker never waits on this actor.
    // Up to two inbox lanes plus one outgoing lane: 192 reserved entries /
    // 3MiB, leaving 128 entries and 1MiB for ordinary output. A lane costs
    // its actual fixed queue reservation, never 64 maximum-size datagrams.
    return total+slots+lanes*64<=(_inboxReady?320:128) && bytes+slots*60000+lanes*1024*1024<=4*1024*1024;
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
        NSDictionary *record=@{@"peer":p,@"key":der,@"address":ip,@"port":@(endpoint.port),@"fingerprint":[NSData dataWithBytes:fingerprint length:64],@"known":@(known),@"ticket":@(ticket),@"created":@([self clock]),@"crypto":@0,@"cap_revision":@1};
        self->_records[p]=record;if(!old)[self->_order addObject:p];selected=record;return LT_IC_OK;
    }];
    if(result==LT_IC_OK)*snapshot=selected;return result;
}
// Capabilities are observations attached to this exact key/endpoint/ticket,
// never an authorization or a claim that a listener has been prepared.
- (void)updateCapabilities:(NSData *)peer crypto:(NSNumber *)crypto reason:(NSString *)reason {
 NSDictionary *old=_records[peer];if(!old)return;
 if(crypto&&[old[@"crypto"]isEqual:crypto])return;
 LTIPFileLane *inbox=_inbox[peer];if(inbox){[inbox stop];[_inbox removeObjectForKey:peer];}
 [_held removeObjectForKey:peer];
 NSMutableDictionary *updated=[old mutableCopy];uint64_t revision=[old[@"cap_revision"]unsignedLongLongValue];
 if(!revision||revision==UINT64_MAX){updated[@"cap_revision"]=@0;updated[@"crypto"]=@0;}
 else {updated[@"cap_revision"]=@(revision+1);if(crypto)updated[@"crypto"]=crypto;}
 _records[peer]=[updated copy];
 if(_fileChecked&&[_filePeer isEqual:peer]){[self report:reason text:@""];[self stopFilesOnQueue];}
}
- (NSDictionary *)fileCapabilities:(NSData *)peer {
 __block NSDictionary *out=nil;(void)[self run:^int32_t{
  if(self->_closed)return LT_IC_NOT_READY;NSDictionary *r=self->_records[peer];if(!r)return LT_IC_NOT_READY;
  LT_DContact contact{};BOOL same=[self contactForPeer:peer output:&contact]&&
    [r[@"address"]isEqual:addressBytes(contact.profile.source)]&&[r[@"port"]unsignedIntValue]==contact.profile.source.port;
  uint32_t options=same?contact.profile.options:0,crypto=[r[@"crypto"]unsignedIntValue];
  uint64_t revision=[r[@"cap_revision"]unsignedLongLongValue];BOOL confirmed=r[@"lane"]&&[r[@"known"]unsignedIntValue]==1;
  uint32_t flags=(confirmed?1u:0u)|(same&&contact.online?2u:0u)|((options&0x02240000)==0x02240000?4u:0u)|((crypto&0x40500004)==0x40500004?8u:0u)|((crypto&0x40900004)==0x40900004?16u:0u);
  out=@{@"options":@(options),@"crypto":@(crypto),@"flags":@(flags),@"ticket":r[@"ticket"],@"revision":@(revision),@"address":r[@"address"],@"port":r[@"port"]};return LT_IC_OK;
 }];return out;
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
        NSMutableDictionary *active=[r mutableCopy];active[@"lane"]=lane;active[@"known"]=@1;self->_records[p]=[active copy];[self drainHeld:p];LT_DContact presence{};if([self contactForPeer:p output:&presence]){self->_presenceDirty=YES;[self noticePresence];}return LT_IC_OK;
    }];
}
- (NSArray<NSDictionary *> *)snapshots {
    __block NSArray *rows=@[];(void)[self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;[self expire];NSMutableArray *copy=[NSMutableArray new];for(NSData *p in self->_order)[copy addObject:self->_records[p]];rows=[copy copy];return LT_IC_OK;}];return rows;
}
- (int32_t)sendToPeer:(NSData *)peer text:(NSData *)text {uint32_t packet=0;return [self sendToPeer:peer text:text packet:&packet];}
- (int32_t)sendToPeer:(NSData *)peer text:(NSData *)text packet:(uint32_t *)packet {
    if(!packet)return LT_IC_ARGUMENT;*packet=0;
    if(peer.length!=68||text.length>LT_CHAT_BODY)return LT_IC_ARGUMENT;NSData *p=[peer copy],*body=[text copy];
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;LTIPChatLane *lane=self->_records[p][@"lane"];if(!lane)return LT_IC_NOT_READY;if(![self room:2])return LT_IC_LIMIT;return [lane sendText:body packet:packet];}];
}
- (BOOL)queueControl:(uint32_t)command body:(NSString *)body peer:(NSData *)peer endpoint:(LT_DEndpoint)endpoint {
    if(_hidden&&((command&255)==1||(command&255)==3||(command&255)==4))return YES;
    if(_control.count>=64||((command&255)!=2&&![self room:1]))return NO;
    if((command&255)>=1&&(command&255)<=4){
        command|=_away?0x100:0;
        // FILEATTACHOPT + CAPFILEENCOPT only after real listener/key/lane
        // preparation. The strict encrypted request/grant checks stay intact.
        if((_files||_inboxReady)&&(command&255)!=2)command|=0x00240000;
    }
    if(!_controlPacket){for(unsigned i=0;i<4&&!_controlPacket;i++){if(SecRandomCopyBytes(kSecRandomDefault,4,(uint8_t *)&_controlPacket)!=errSecSuccess)return NO;_controlPacket&=INT32_MAX;if(_controlPacket>INT32_MAX-64)_controlPacket=0;}}
    if(!_controlPacket||_controlPacket>=INT32_MAX)return NO;
    NSString *own=[[NSString alloc]initWithBytes:LT_ICProvidersIdentity(_providers) length:68 encoding:NSASCIIStringEncoding];
    NSString *text=[NSString stringWithFormat:@"1:%u:%@:LanTrans-Mac:%u:%@",_controlPacket++,own,command,body];
    NSMutableData *wire=[[text dataUsingEncoding:NSUTF8StringEncoding]mutableCopy];[wire increaseLengthBy:1];
    if(wire.length>4096)return NO;
    NSDictionary *owner=@{@"peer":peer,@"address":addressBytes(endpoint),@"port":@(endpoint.port),@"known":@0,@"ticket":@0,@"fingerprint":[[NSMutableData dataWithLength:64] copy]};
    [_control addObject:@{@"packet":[wire copy],@"owner":owner,@"expires":@([self clock]+10000)}];return YES;
}
- (void)controlPacket:(NSData *)data frame:(LT_WirePacket)frame endpoint:(LT_DEndpoint)source {
    (void)[self run:^int32_t{
        if(self->_closed)return LT_IC_NOT_READY;[self expire];
        const uint8_t *bytes=(const uint8_t *)data.bytes;uint32_t mode=frame.command&255;
        if(mode==0)return LT_IC_OK;
        if(mode>=1&&mode<=4){
            LT_DEvent event={};
            if(LT_DDecode(bytes,(uint32_t)data.length,&source,&event)!=LT_D_OK || ((mode!=2)&&(event.options&0x02400000)!=0x02400000)){[self report:@"discovery_rejected" text:@""];return LT_IC_ARGUMENT;}
            NSData *peer=[NSData dataWithBytes:event.token length:68];
            if(!memcmp(event.token,LT_ICProvidersIdentity(self->_providers),68))return LT_IC_OK;
            NSData *ip=addressBytes(source);NSDictionary *active=self->_records[peer];
            if(active[@"lane"] && (![active[@"address"]isEqual:ip]||[active[@"port"]unsignedIntValue]!=source.port)){
                if(mode==2)return LT_IC_NOT_READY; // An EXIT from another endpoint cannot retire the current device.
                // Presence can revoke an old endpoint but cannot authorize a new
                // one. Discard old lanes/ticket and recheck the persisted key at
                // the new endpoint before any business packet is admitted.
                [self updateCapabilities:peer crypto:nil reason:@"file_context_endpoint_changed"];
                [active[@"lane"] stop];[self->_records removeObjectForKey:peer];[self->_order removeObject:peer];[self->_discovered removeObjectForKey:peer];
                [self report:@"peer_endpoint_changed" text:@""];
            }
            if(mode==2){
                if(LT_DReceive(self->_presence,&event,[self clock])==LT_D_OK){[self updateCapabilities:peer crypto:nil reason:@"file_context_peer_exit"];self->_presenceDirty=YES;[self noticePresence];
                    [self->_discovered removeObjectForKey:peer];if(!active[@"lane"]){[self->_records removeObjectForKey:peer];[self->_order removeObject:peer];}}
                return LT_IC_OK;
            }
            NSDictionary *previous=self->_discovered[peer];
            for(NSData *other in self->_discovered)if(![other isEqual:peer]){NSDictionary *r=self->_discovered[other];if([r[@"address"]isEqual:ip]&&[r[@"port"]unsignedIntValue]==source.port)return LT_IC_BUSY;}
            LT_DContact before{};BOOL existed=[self contactForPeer:peer output:&before];
            if(LT_DReceive(self->_presence,&event,[self clock])!=LT_D_OK)return LT_IC_LIMIT;
            // UTF8OPT describes this packet's text encoding, not a change in
            // peer capability. Windows ANSENTRY adds it while broadcasts do not.
            // Preserve every other option/identity/endpoint/offline revocation.
            BOOL changed=!existed||!before.online||((before.profile.options^event.options)&~uint32_t(0x00800000))!=0||before.profile.name_length!=event.name_length||before.profile.host_length!=event.host_length||
                memcmp(before.profile.name,event.name,event.name_length)||memcmp(before.profile.host,event.host,event.host_length)||
                memcmp(before.profile.source.address,event.source.address,4)||before.profile.source.port!=event.source.port;
            if(changed){NSString *reason=!existed||!before.online?@"file_context_presence_restored":((before.profile.options^event.options)&~uint32_t(0x00800000))!=0?@"file_context_options_changed":@"file_context_profile_changed";[self updateCapabilities:peer crypto:nil reason:reason];self->_presenceDirty=YES;}[self noticePresence];[self drainPresenceActions];
            if(!previous && self->_discovered.count>=32)return LT_IC_LIMIT; // Presence already accepted independently.
            uint64_t now=[self clock];BOOL same=previous&&[previous[@"address"]isEqual:ip]&&[previous[@"port"]unsignedIntValue]==source.port;
            NSMutableDictionary *seen=same?[previous mutableCopy]:[NSMutableDictionary new];
            seen[@"address"]=ip;seen[@"port"]=@(source.port);seen[@"seen"]=@(now);seen[@"name"]=[NSData dataWithBytes:event.name length:event.name_length];self->_discovered[peer]=seen;
            uint64_t last=[seen[@"requested"]unsignedLongLongValue];
            if(!last||now-last>=500){
                NSUInteger slots=1;if((self->_controlPacket&&self->_controlPacket>INT32_MAX-slots)||self->_control.count+slots>64||![self room:slots])return LT_IC_LIMIT;
                if(![self queueControl:0x72 body:@"40500004" peer:peer endpoint:source])return LT_IC_LIMIT;
                seen[@"requested"]=@(now);
            }
            return LT_IC_OK;
        }
        if(mode!=0x72&&mode!=0x73){[self report:@"legacy_business_not_supported" text:@""];return LT_IC_NOT_READY;}
        if(frame.user.length!=68)return LT_IC_ARGUMENT;
        NSData *peer=[NSData dataWithBytes:bytes+frame.user.offset length:68];NSDictionary *r=self->_discovered[peer];
        if(!r || ![r[@"address"]isEqual:addressBytes(source)] || [r[@"port"]unsignedIntValue]!=source.port){[self report:@"key_without_discovery" text:@""];return LT_IC_NOT_READY;}
        const uint8_t *body=bytes+frame.body.offset;uint32_t length=frame.body.length;
        if(mode==0x72){
            if(LT_ICProvidersValidRequest(body,length)!=LT_IC_OK)return LT_IC_ARGUMENT;
            uint64_t now=[self clock],last=[r[@"answered"]unsignedLongLongValue];if(last&&now-last<500)return LT_IC_BUSY;
            uint8_t answer[1024];uint32_t n=0;if(LT_ICProvidersPublicAnswer(self->_providers,answer,1024,&n)!=LT_IC_OK)return LT_IC_ERROR;
            NSString *text=[[NSString alloc]initWithBytes:answer length:n encoding:NSASCIIStringEncoding];
            if(![self queueControl:0x73 body:text peer:peer endpoint:source])return LT_IC_LIMIT;
            NSMutableDictionary *updated=[r mutableCopy];updated[@"answered"]=@(now);self->_discovered[peer]=updated;return LT_IC_OK;
        }
        uint8_t der[4096];uint32_t n=0,crypto=0;
        if(LT_ICProvidersDecodeAnswerCapabilities(body,length,der,4096,&n,&crypto)!=LT_IC_OK){[self updateCapabilities:peer crypto:@0 reason:@"file_context_crypto_rejected"];[self report:@"peer_key_rejected" text:@""];return LT_IC_ARGUMENT;}
        uint64_t previous=[self->_records[peer][@"ticket"]unsignedLongLongValue];NSDictionary *snapshot=nil;
        int32_t status=[self offerPeer:peer key:[NSData dataWithBytes:der length:n] endpoint:source snapshot:&snapshot];
        if(status){[self updateCapabilities:peer crypto:@0 reason:@"file_context_crypto_rejected"];[self report:@"peer_key_rejected" text:@""];return status;}
        [self updateCapabilities:peer crypto:@(crypto) reason:@"file_context_crypto_changed"];
        if(previous!=[snapshot[@"ticket"]unsignedLongLongValue])LTIPReport(self->_host,@"peer_offer_ready",[[NSString alloc]initWithData:peer encoding:NSASCIIStringEncoding]);
        return LT_IC_OK;
    }];
}
// Background ingress shares identity/UDP with discovery, but owns receive-only
// per-peer stream engines. They never accept on the selected outgoing listener.
- (int32_t)startInboxUDP:(int)udp generation:(uint64_t)generation {
 return [self run:^int32_t{if(self->_closed||udp<0||!generation)return LT_IC_NOT_READY;
  self->_inboxUDP=udp;self->_inboxGeneration=generation;self->_inboxReady=YES;[self refreshFileAnnouncement];return LT_IC_OK;}];
}
- (LTIPFileLane *)inboxLane:(NSData *)peer {
 LTIPFileLane *lane=_inbox[peer];if(lane)return lane;
 if(!_inboxReady||_inbox.count>=2||![self room:0 lanes:1])return nil;
 NSDictionary *r=_records[peer];LT_DContact contact{};
 if(!r[@"lane"]||[r[@"known"]unsignedIntValue]!=1||![self contactForPeer:peer output:&contact]||!contact.online||
    ![r[@"address"]isEqual:addressBytes(contact.profile.source)]||[r[@"port"]unsignedIntValue]!=contact.profile.source.port)return nil;
 uint64_t context=allocateFileContext();if(!context)return nil;
 uint32_t address=0;memcpy(&address,[r[@"address"]bytes],4);
 lane=[[LTIPFileLane alloc]initWithProviders:_providers peer:peer key:r[@"key"] address:address port:[r[@"port"]unsignedShortValue] udp:_inboxUDP listener:-2 generation:_inboxGeneration host:_host];
 if(lane){lane.context=context;_inbox[peer]=lane;}return lane;
}
- (NSDictionary *)inboxContext:(NSData *)peer {
 __block NSDictionary *result=nil;[self run:^int32_t{LTIPFileLane *lane=self->_inbox[peer];NSDictionary *r=self->_records[peer];
  if(lane&&r[@"lane"])result=@{@"context":@(lane.context),@"ticket":r[@"ticket"],@"revision":r[@"cap_revision"]};return LT_IC_OK;}];return result;
}
- (int32_t)inboxCommand:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path peer:(NSData *)peer context:(uint64_t)context ticket:(uint64_t)ticket revision:(uint64_t)revision {
 return [self run:^int32_t{NSDictionary *r=[self inboxContext:peer];
  if(!r||operation<2||operation>4||[r[@"context"]unsignedLongLongValue]!=context||[r[@"ticket"]unsignedLongLongValue]!=ticket||[r[@"revision"]unsignedLongLongValue]!=revision)return LT_IC_NOT_READY;
  return [self->_inbox[peer] command:operation transfer:transfer path:path];}];
}
- (void)stopInbox {
 [self run:^int32_t{self->_inboxReady=NO;for(LTIPFileLane *lane in self->_inbox.allValues)[lane stop];[self->_inbox removeAllObjects];[self->_held removeAllObjects];[self refreshFileAnnouncement];return LT_IC_OK;}];
}
- (void)drainHeld:(NSData *)peer {
 NSDictionary *held=_held[peer];NSDictionary *r=_records[peer];if(!held||!r[@"lane"])return;
 [_held removeObjectForKey:peer];
 if([held[@"ticket"]unsignedLongLongValue]!=[r[@"ticket"]unsignedLongLongValue]||[self clock]-[held[@"time"]unsignedLongLongValue]>=120000)return;
 NSData *packet=held[@"packet"];LTIPFileLane *lane=[self inboxLane:peer];
 if(![lane receive:packet]){uint32_t address=0;memcpy(&address,[r[@"address"]bytes],4);[r[@"lane"]routePacket:packet address:address port:[r[@"port"]unsignedShortValue]];}
}
- (BOOL)routePacket:(NSData *)packet address:(uint32_t)networkAddress port:(uint16_t)hostPort {
    if(!packet.length||packet.length>60000)return NO;
    __block BOOL allowed=NO;(void)[self run:^int32_t{if(!self->_closed)allowed=[self admitAddress:networkAddress];return LT_IC_OK;}];
    if(!allowed){usleep(5000);return YES;}
    NSData *data=[packet copy];BOOL ip2=data.length>=4&&!memcmp(data.bytes,"IP2:",4);
    LT_WirePacket frame{};BOOL ack=NO;
    if(!ip2){
        if(LT_WireParseV1((const uint8_t *)data.bytes,(uint32_t)data.length,&frame)!=0){[self report:@"datagram_rejected" text:@""];return YES;}
        ack=(frame.command&255)==0x21;
        if(!ack){LT_DEndpoint source{};memcpy(source.address,&networkAddress,4);source.port=hostPort;[self controlPacket:data frame:frame endpoint:source];return YES;}
    }
    __block BOOL handled=ip2||ack;NSData *address=[NSData dataWithBytes:&networkAddress length:4];
    (void)[self run:^int32_t{
        if(self->_closed)return LT_IC_NOT_READY;
        if(ack && [self active])handled=YES;
        for(NSDictionary *r in self->_records.allValues){LTIPChatLane *lane=r[@"lane"];
            if(ip2&&self->_inboxReady&&[r[@"address"]isEqual:address]&&[r[@"port"]unsignedIntValue]==hostPort){
                NSData *peer=r[@"peer"];
                if(!lane&&[r[@"known"]unsignedIntValue]==1){[self confirmPeer:peer ticket:[r[@"ticket"]unsignedLongLongValue] fingerprint:r[@"fingerprint"]];lane=self->_records[peer][@"lane"];}
                if(!lane){if(!self->_held[peer]&&self->_held.count<8){self->_held[peer]=@{@"packet":data,@"ticket":r[@"ticket"],@"time":@([self clock])};LTIPReport(self->_host,@"inbox_trust_required",[[NSString alloc]initWithData:peer encoding:NSASCIIStringEncoding]);}return LT_IC_OK;}
                {LTIPFileLane *receiver=[self inboxLane:peer];if([receiver receive:data])return LT_IC_OK;}
            }
            if(lane && [r[@"address"] isEqual:address] && [r[@"port"] unsignedIntValue]==hostPort){
            handled=YES;if(ip2&&self->_files&&[r[@"peer"]isEqual:self->_filePeer]&&[self->_files receive:data])return LT_IC_OK;
            if(![self room:ip2?2:0]){[self report:@"peer_output_backpressure" text:@""];return LT_IC_LIMIT;}
            [lane routePacket:data address:networkAddress port:hostPort];return LT_IC_OK;
        }}
        if(handled)[self report:@"peer_source_unknown" text:@""];return LT_IC_NOT_READY;
    }];return handled;
}
- (int32_t)tick {
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;[self expire];
        for(NSData *peer in [self->_inbox.allKeys copy]){if([self->_inbox[peer] tick]!=LT_IC_OK){[self->_inbox[peer] stop];[self->_inbox removeObjectForKey:peer];}}
        if(self->_files&&[self->_files tick]!=LT_IC_OK){[self stopFilesOnQueue];[self report:@"file_lane_stopped" text:@""];}
        LT_DStats stats{};LT_DStatus(self->_presence,&stats);uint32_t before[LT_D_CONTACTS]={};
        for(uint32_t i=0;i<stats.contacts;i++){LT_DContact c{};LT_DGet(self->_presence,i,&c);before[i]=c.online;}
        if(LT_DTick(self->_presence,[self clock])!=LT_D_OK)return LT_IC_ERROR;
        for(uint32_t i=0;i<stats.contacts;i++){LT_DContact c{};LT_DGet(self->_presence,i,&c);if(before[i]!=c.online){[self updateCapabilities:[NSData dataWithBytes:c.profile.token length:68] crypto:nil reason:@"file_context_presence_expired"];self->_presenceDirty=YES;}}
        if(self->_announcing&&self->_refreshInterfaces&&[self clock]-self->_lastInterfaceRefresh>=10000){NSArray *targets=LTIPBroadcastEndpoints();if(targets)self->_broadcasts=targets;else [self report:@"discovery_interfaces_failed" text:@""];self->_lastInterfaceRefresh=[self clock];}
        [self noticePresence];[self drainPresenceActions];
        for(NSDictionary *r in self->_records.allValues){LTIPChatLane *lane=r[@"lane"];if(lane){if(![self room:lane.stats.pending])return LT_IC_LIMIT;int32_t result=[lane tick];if(result)return result;}}return LT_IC_OK;}];
}
- (BOOL)validWire:(NSDictionary *)record {
    if(_closed||[self clock]>=[record[@"expires"]unsignedLongLongValue])return NO;
    if([record[@"file"]boolValue])return [(record[@"fileLane"]?:_files) outboundCurrent:record];
    LTIPChatLane *lane=record[@"owner"][@"lane"];return lane?[lane outboundCurrent:record]:YES;
}
- (NSDictionary *)takeFileWire {
 LTIPFileLane *lane=_files;NSData *peer=_filePeer;
 NSDictionary *wire=[lane takeOutbound];
 if(!wire&&_inbox.count){NSArray *peers=_inbox.allKeys;for(NSUInteger i=0;i<peers.count;i++){NSUInteger n=(_inboxCursor+i)%peers.count;NSData *p=peers[n];LTIPFileLane *candidate=_inbox[p];wire=[candidate takeOutbound];if(wire){lane=candidate;peer=p;_inboxCursor=(n+1)%peers.count;break;}}}
 if(!wire)return nil;
 return @{@"packet":wire[@"packet"],@"owner":_records[peer],@"fileLane":lane,@"expires":wire[@"expires"],@"file":@YES,@"transfer":wire[@"transfer"],@"offer":wire[@"offer"],@"epoch":wire[@"epoch"]};
}
- (NSDictionary *)takeAvailable {
    if(_closed)return nil;
    // A just-prepared lane must advertise before its first offer; otherwise
    // the Windows receiver still selects using the previous host capabilities.
    // Only the bounded transition batch takes priority over file round-robin.
    if(_filePresenceBudget){
        NSUInteger i=0;while(i<_control.count&&_filePresenceBudget){NSDictionary *wire=_control[i];NSData *data=wire[@"packet"];LT_WirePacket f{};
            if(LT_WireParseV1((const uint8_t *)data.bytes,(uint32_t)data.length,&f)==0&&(f.command&255)>=1&&(f.command&255)<=4){
                [_control removeObjectAtIndex:i];--_filePresenceBudget;if([self validWire:wire])return wire;continue;
            }++i;
        }_filePresenceBudget=0;
    }
    BOOL fileTurn=_preferFiles;_preferFiles=!_preferFiles;
    if(fileTurn){NSDictionary *wire=[self takeFileWire];if(wire)return wire;}
    while(_control.count&&![self validWire:_control.firstObject])[_control removeObjectAtIndex:0];
    if(_control.count&&(_preferControl||!_order.count)){NSDictionary *packet=_control.firstObject;[_control removeObjectAtIndex:0];_preferControl=NO;return packet;}
    for(NSUInteger i=0;i<_order.count;i++){NSUInteger at=(_cursor+i)%_order.count;NSDictionary *r=_records[_order[at]];NSDictionary *wire=[r[@"lane"]takeOutboundRecord];if(wire){_cursor=(at+1)%_order.count;_preferControl=YES;NSMutableDictionary *packet=[wire mutableCopy];packet[@"owner"]=r;return [packet copy];}}
    if(_control.count){NSDictionary *packet=_control.firstObject;[_control removeObjectAtIndex:0];_preferControl=NO;return packet;}return [self takeFileWire];
}
- (NSDictionary *)takeOutbound {__block NSDictionary *packet=nil;(void)[self run:^int32_t{packet=[self takeAvailable];return LT_IC_OK;}];return packet;}
- (NSDictionary *)peekOutbound {__block NSDictionary *packet=nil;(void)[self run:^int32_t{if(self->_leased && ![self validWire:self->_leased])self->_leased=nil;if(!self->_leased)self->_leased=[self takeAvailable];packet=self->_leased;return LT_IC_OK;}];return packet;}
- (BOOL)sendOutbound:(NSDictionary *)packet perform:(void (^)(void))send {
 __block BOOL sent=NO;(void)[self run:^int32_t{
  if(packet!=self->_leased||![self validWire:packet])return LT_IC_NOT_READY;
  if([packet[@"file"]boolValue])sent=[(packet[@"fileLane"]?:self->_files) sendOutbound:packet perform:send];else {send();sent=YES;}
  return LT_IC_OK;
 }];return sent;
}
- (int32_t)finishOutbound:(NSDictionary *)packet {return [self run:^int32_t{if(!packet||packet!=self->_leased)return LT_IC_ARGUMENT;self->_leased=nil;return LT_IC_OK;}];}
- (int32_t)refreshContacts { return [self run:^int32_t{
 if(self->_closed||!self->_announcing)return LT_IC_NOT_READY;
 if(self->_hidden)return LT_IC_OK; // Refresh must never expose an invisible user.
 if(LT_DRefresh(self->_presence,[self clock])!=LT_D_OK)return LT_IC_ERROR;
 [self drainPresenceActions];return LT_IC_OK;
}]; }
- (int32_t)setVisible:(BOOL)visible {
    return [self run:^int32_t{
        if(self->_closed)return LT_IC_NOT_READY;
        if(self->_hidden==!visible)return LT_IC_OK;
        self->_hidden=!visible;
        // Invalidate already queued and leased presence before allowing another
        // pump send. File/chat leases remain owned by their existing context.
        [self refreshFileAnnouncement];
        if(!visible&&self->_announcing){
            NSMutableArray *targets=[self->_broadcasts mutableCopy];
            LT_DStats stats{};LT_DStatus(self->_presence,&stats);
            for(uint32_t i=0;i<stats.contacts&&targets.count<48;i++){
                LT_DContact c{};LT_DGet(self->_presence,i,&c);
                NSDictionary *r=@{@"address":addressBytes(c.profile.source),@"port":@(c.profile.source.port)};
                if(![targets containsObject:r])[targets addObject:r];
            }
            for(NSDictionary *r in targets){LT_DEndpoint endpoint{};memcpy(endpoint.address,[r[@"address"]bytes],4);endpoint.port=[r[@"port"]unsignedShortValue];
                if(![self queueControl:0x03c00002 body:@"" peer:[NSData data] endpoint:endpoint])[self report:@"visibility_exit_backpressure" text:@""];
            }
        }
        return LT_IC_OK;
    }];
}
- (void)setDisplayName:(NSString *)name {NSString *copy=[name copy];(void)[self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;self->_displayName=copy;if(self->_announcing){LT_DRefresh(self->_presence,[self clock]);[self drainPresenceActionsWithMode:4];}return LT_IC_OK;}];}
- (int32_t)setAway:(BOOL)away {
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;if(self->_away==away)return LT_IC_OK;self->_away=away;
        if(self->_announcing){LT_DRefresh(self->_presence,[self clock]);[self drainPresenceActionsWithMode:4];}return LT_IC_OK;}];
}
- (int32_t)copyPublicKey:(uint8_t *)output capacity:(uint32_t)capacity length:(uint32_t *)length {
    return [self run:^int32_t{if(self->_closed)return LT_IC_NOT_READY;return LT_ICProvidersPublicKey(self->_providers,output,capacity,length);}];
}
- (int32_t)enableFiles:(NSData *)peer udp:(int)udp listener:(int)listener generation:(uint64_t)generation {
 NSData *copy=[peer copy];return [self run:^int32_t{
  if(self->_closed)return LT_IC_NOT_READY;if(self->_files)return LT_IC_BUSY;
  if(![self room:0 lanes:1])return LT_IC_LIMIT;
  // Reserve the complete transition atomically, alongside file capacity.
  // Existing chat/control output keeps its bounded queue; a leased output
  // must finish before preparation can invalidate any prior presence lease.
  NSUInteger pending=self->_control.count,bytes=0;
  for(NSDictionary *wire in self->_control)bytes+=[wire[@"packet"]length];
  for(NSDictionary *record in self->_records.allValues){LTIPChatLane *lane=record[@"lane"];if(lane){NSUInteger n=0,b=0;[lane outputCount:&n bytes:&b];pending+=n;bytes+=b;}}
  LT_DStats presenceStats{};LT_DStatus(self->_presence,&presenceStats);
  NSUInteger targets=self->_broadcasts.count+presenceStats.contacts;
  if(self->_announcing&&(self->_leased||targets>64||self->_control.count+targets>64||pending+self->_inbox.count*64+64+targets>320||bytes+self->_inbox.count*1024*1024+1024*1024+targets*4096+60000>4*1024*1024))return LT_IC_LIMIT;
  NSDictionary *r=self->_records[copy];if(!r[@"lane"])return LT_IC_NOT_READY;
  uint64_t context=allocateFileContext();if(!context)return LT_IC_LIMIT;
  uint32_t address=0;memcpy(&address,[r[@"address"]bytes],4);
  self->_files=[[LTIPFileLane alloc]initWithProviders:self->_providers peer:copy key:r[@"key"] address:address port:[r[@"port"]unsignedShortValue] udp:udp listener:listener generation:generation host:self->_host];
  if(!self->_files)return LT_IC_ERROR;self->_filePeer=copy;self->_fileContext=context;self->_files.context=context;[self refreshFileAnnouncement];return LT_IC_OK;
 }];
}
- (int32_t)fileCommand:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path {
 NSData *copy=[path copy];return [self run:^int32_t{if(self->_closed||!self->_files||self->_fileChecked)return LT_IC_NOT_READY;return [self->_files command:operation transfer:transfer path:copy];}];
}
- (BOOL)fileEligible:(NSDictionary *)row {return row&&[row[@"revision"]unsignedLongLongValue]&&([row[@"flags"]unsignedIntValue]&23)==23;}
- (int32_t)enableFilesChecked:(NSData *)peer ticket:(uint64_t)ticket revision:(uint64_t)revision udp:(int)udp listener:(int)listener generation:(uint64_t)generation {
 return [self run:^int32_t{NSDictionary *row=[self fileCapabilities:peer];
  if(![self fileEligible:row]||[row[@"ticket"]unsignedLongLongValue]!=ticket||[row[@"revision"]unsignedLongLongValue]!=revision)return LT_IC_NOT_READY;
  int32_t result=[self enableFiles:peer udp:udp listener:listener generation:generation];
  if(!result){self->_fileChecked=YES;self->_fileTicket=ticket;self->_fileRevision=revision;}return result;
 }];
}
- (NSDictionary *)fileContext:(NSData *)peer {
 __block NSDictionary *out=nil;(void)[self run:^int32_t{
  if(self->_closed||!self->_files||![self->_filePeer isEqual:peer])return LT_IC_NOT_READY;
  if(self->_fileChecked){NSDictionary *caps=[self fileCapabilities:peer];
   if(![self fileEligible:caps]||[caps[@"ticket"]unsignedLongLongValue]!=self->_fileTicket||[caps[@"revision"]unsignedLongLongValue]!=self->_fileRevision){[self stopFilesOnQueue];return LT_IC_NOT_READY;}}
  out=@{@"context":@(self->_fileContext),@"ticket":@(self->_fileTicket),@"revision":@(self->_fileRevision),@"checked":@(self->_fileChecked)};return LT_IC_OK;
 }];return out;
}
- (int32_t)fileCommandChecked:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path peer:(NSData *)peer ticket:(uint64_t)ticket revision:(uint64_t)revision context:(uint64_t)context {
 NSData *copy=[path copy];return [self run:^int32_t{NSDictionary *current=[self fileContext:peer];
  if(!current||!self->_fileChecked||self->_fileContext!=context||self->_fileTicket!=ticket||self->_fileRevision!=revision)return LT_IC_NOT_READY;
  return [self->_files command:operation transfer:transfer path:copy];
 }];
}
- (void)stopFiles {(void)[self run:^int32_t{[self stopFilesOnQueue];return LT_IC_OK;}];}
- (void)stop {
    if(dispatch_get_specific((__bridge void *)self))[NSException raise:@"LTIPDirectoryStopFromControl" format:@"Stop outside control callbacks"];
    (void)[self run:^int32_t{[self closeOnQueue];return LT_IC_OK;}];
}
@end
