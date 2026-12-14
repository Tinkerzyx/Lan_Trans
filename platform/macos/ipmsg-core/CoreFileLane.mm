#import "CoreFileLane.h"
#import "CoreFileContext.h"
#include "FileHostBridge.h"
#include <chrono>
#include <cstring>
#include <memory>
static uint64_t fileNow(){return lt_files::fileClockMilliseconds();}
@interface LTIPFileLane(){
 LT_ICFileKeys *_keys;
 std::unique_ptr<lt_files::CoreFileHost> _bridge;
 std::unique_ptr<lt_files::Engine> _engine;
 id<LTIPCoreHost> _host;
 NSString *_peer;
 uint64_t _currentTransfer;uint32_t _state,_direction;
}
@end
@implementation LTIPFileLane
- (instancetype)initWithProviders:(LT_ICProviders *)providers peer:(NSData *)peer key:(NSData *)der address:(uint32_t)address port:(uint16_t)port udp:(int)udp listener:(int)listener generation:(uint64_t)generation host:(id<LTIPCoreHost>)host {
 self=[super init];if(!self)return nil;
 if(LT_ICProvidersSharedFileKeys(providers,(const uint8_t*)peer.bytes,(uint32_t)peer.length,(const uint8_t*)der.bytes,(uint32_t)der.length,&_keys)!=LT_IC_OK)return nil;
 try{
  _host=host;_peer=[[NSString alloc]initWithData:peer encoding:NSASCIIStringEncoding];
  _bridge=std::make_unique<lt_files::CoreFileHost>(generation);
  std::string own((const char*)LT_ICProvidersIdentity(providers),68),remote((const char*)peer.bytes,peer.length);
  _engine=std::make_unique<lt_files::Engine>(*_bridge,own,remote,LT_ICFileOwnKey(_keys),LT_ICFilePeerKey(_keys),address,port,0,udp,true,listener);
  _engine->tick(fileNow());return self;
 }catch(...){[self stop];return nil;}
}
- (void)dealloc {[self stop];}
- (BOOL)receive:(NSData *)packet {return _engine&&!_bridge->stopping()&&_engine->receive((const uint8_t*)packet.bytes,(uint32_t)packet.length,fileNow());}
- (int32_t)command:(uint32_t)operation transfer:(uint64_t)transfer path:(NSData *)path {
 if(!_engine||_bridge->stopping())return LT_IC_NOT_READY;
 if(operation<1||operation>5||!transfer||((operation==1||operation==5)&&transfer>=(uint64_t(1)<<63))||path.length>4096)return LT_IC_ARGUMENT;
 if(operation>=2&&operation<=4&&(_currentTransfer!=transfer||_state>=4||(operation==2&&(_direction!=0||_state!=2))||(operation==4&&(_direction!=0||_state!=2))))return LT_IC_NOT_READY;
 if(((operation<=2||operation==5)&&(!path.length||memchr(path.bytes,0,path.length)))||((operation==3||operation==4)&&path.length))return LT_IC_ARGUMENT;
 try {
 using C=lt_session::Command;
 C command(operation==5?C::ImageOffer:operation==1?C::FileOffer:operation==2?C::FileSave:operation==3?C::FileCancel:C::FileReject);command.request=transfer;
 if(path.length)command.bytes.assign((const uint8_t*)path.bytes,(const uint8_t*)path.bytes+path.length);
 _engine->command(command,fileNow());return _bridge->stopping()?LT_IC_LIMIT:LT_IC_OK;
 }catch(...){_bridge->cancel();return LT_IC_ERROR;}
}
- (void)reportDiagnostics {
 if(!_bridge)return;
 auto counts=_bridge->takeDiagnostics();
 static NSString *const codes[]={@"file_request_accepted",@"file_request_complete",@"file_request_authorized",@"file_request_rejected",@"file_body_started",@"file_transfer_failed",@"file_transfer_sent",@"file_transfer_saved",@"file_request_outer_rejected",@"file_request_encoding_rejected",@"file_request_rsa_rejected",@"file_request_cbc_rejected",@"file_request_signature_rejected",@"file_request_fields_rejected",@"file_request_grant_rejected"};
 for(unsigned i=0;i<lt_files::DiagnosticCount;i++)if(counts[i])[_host coreReport:codes[i] text:[NSString stringWithFormat:@"%u",counts[i]]];
 lt_files::Trace trace{};uint64_t dropped=0;unsigned budget=0;
 while(budget++<128&&_bridge->takeTrace(trace,dropped)){
  NSMutableDictionary *record=[@{@"generation":@(trace.generation),@"context":@(self.context),@"transfer":@(trace.transfer),@"offer":@(trace.offer),@"packet":@(trace.packet),@"command":@(trace.command),@"suite":@(trace.suite),@"category":@(trace.category),@"direction":@(trace.direction),@"elapsed_ms":@(trace.elapsed),@"done":@(trace.done),@"total":@(trace.total),@"dropped":@(dropped),@"error":@(trace.error),@"format":@(trace.format)} mutableCopy];
  if(trace.category==203)[record addEntriesFromDictionary:@{@"idle_ms":@(trace.idle_ms),@"tick_gap_ms":@(trace.tick_gap_ms),@"pending_bytes":@(trace.pending_bytes),@"output_offset":@(trace.output_offset),@"output_payload":@(trace.output_payload),@"producer_status":@(trace.producer_status),@"producer_ms":@(trace.producer_ms),@"socket_writable":@(trace.socket_writable),@"io_flags":@(trace.io_flags)}];
  if(trace.direction==1&&(trace.category==203||(trace.category>=104&&trace.category<=108)))[record addEntriesFromDictionary:@{@"drain_updates":@(trace.sender.drain_updates),@"send_idle_max_ms":@(trace.sender.send_idle_max_ms),@"select_calls":@(trace.sender.select_calls),@"select_zero":@(trace.sender.select_zero),@"select_writable":@(trace.sender.select_writable),@"select_unwritable":@(trace.sender.select_unwritable),@"select_errors":@(trace.sender.select_errors),@"send_calls":@(trace.sender.send_calls),@"send_positive":@(trace.sender.send_positive),@"send_short":@(trace.sender.send_short),@"send_again":@(trace.sender.send_again),@"send_intr":@(trace.sender.send_intr),@"send_errors":@(trace.sender.send_errors),@"stall_tick_max_ms":@(trace.sender.stall_tick_max_ms),@"stall_tick_current_ms":@(trace.sender.stall_tick_current_ms),@"pending_max":@(trace.sender.pending_max),@"tcp_info_known":@(trace.tcp_info_known),@"tcp_send_window":@(trace.tcp_send_window),@"tcp_send_buffer":@(trace.tcp_send_buffer),@"tcp_retransmit_bytes":@(trace.tcp_retransmit_bytes),@"tcp_rto_ms":@(trace.tcp_rto_ms)}];
  NSData *json=[NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:NULL];
  if(json)[_host coreReport:@"file_trace" text:[[NSString alloc]initWithData:json encoding:NSUTF8StringEncoding]];
 }
}
- (int32_t)tick {
 if(!_engine)return LT_IC_NOT_READY;
 [self reportDiagnostics];
 lt_files::CoreFileEvent event{};unsigned count=0;
 while(count++<128&&_bridge->take(event)){
  NSString *name=event.name.empty()?@"":[[NSString alloc]initWithBytes:event.name.data() length:event.name.size() encoding:NSUTF8StringEncoding];
  if(!name){_bridge->cancel();return LT_IC_ERROR;}
  if(event.state==1||event.state==2||event.id==_currentTransfer){_currentTransfer=event.id;_state=event.state;_direction=event.direction;}
  NSDictionary *info=@{@"context":[NSString stringWithFormat:@"%llu",(unsigned long long)self.context],@"generation":[NSString stringWithFormat:@"%llu",(unsigned long long)event.generation],@"transfer":[NSString stringWithFormat:@"%llu",(unsigned long long)event.id],@"total":[NSString stringWithFormat:@"%llu",(unsigned long long)event.total],@"completed":[NSString stringWithFormat:@"%llu",(unsigned long long)event.done],@"state":@(event.state),@"direction":@(event.direction),@"attribute":@(event.attribute),@"error":@(event.error),@"name":name};
  if([_host respondsToSelector:@selector(coreFileEvent:peer:)])[_host coreFileEvent:info peer:_peer];
 }
 return _bridge->stopping()?LT_IC_LIMIT:LT_IC_OK;
}
- (NSDictionary *)takeOutbound {
 if(!_engine||_bridge->stopping())return nil;lt_files::CoreFileDatagram wire{};
 while(_bridge->takeDatagram(wire)){if(wire.expires<=fileNow())continue;
  return @{@"packet":[NSData dataWithBytes:wire.bytes.data() length:wire.bytes.size()],@"address":[NSData dataWithBytes:&wire.address length:4],@"port":@(wire.port),@"expires":@(wire.expires),@"transfer":@(wire.transfer),@"offer":@(wire.offer),@"epoch":@(wire.epoch)};
 }return nil;
}
- (BOOL)outboundCurrent:(NSDictionary *)wire {return _engine&&_bridge->outboundCurrent([wire[@"transfer"]unsignedLongLongValue],[wire[@"offer"]unsignedIntValue],[wire[@"epoch"]unsignedLongLongValue]);}
- (BOOL)sendOutbound:(NSDictionary *)wire perform:(void (^)(void))send {
 if(!_engine)return NO;
 return _bridge->sendCurrent([wire[@"transfer"]unsignedLongLongValue],[wire[@"offer"]unsignedIntValue],[wire[@"epoch"]unsignedLongLongValue],[&]{send();});
}
- (void)stop {if(_bridge)_bridge->cancel();_engine.reset();[self reportDiagnostics];_bridge.reset();LT_ICFileKeysFree(_keys);_keys=nullptr;_host=nil;}
@end
