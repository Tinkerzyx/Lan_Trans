#include "MacSessionRuntime.h"
#include "../../shared/engine/Chat.h"
#include <chrono>
#include <cstring>
#include <new>
#include <thread>
struct LT_MSession {std::shared_ptr<lt_session::Worker> worker;};
namespace {
uint64_t nowMs(){return static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count());}
bool text(const uint8_t *p,uint32_t n,uint32_t limit){return p&&n&&n<=limit&&!LT_ChatValidText(p,n);}
void clear(uint8_t *p,uint32_t n){if(p)lt_crypto::wipe(p,std::min<uint32_t>(n,60000));}
template<class F>int32_t guard(F work) noexcept {try{return work();}catch(const std::bad_alloc &){return LT_MS_MEMORY;}catch(...){return LT_MS_ARGUMENT;}}
bool append(lt_session::Worker &w,uint32_t kind,const uint8_t *p,uint32_t n,uint32_t packet,uint64_t request,int32_t code){
 if(w.events.size()>=128||w.eventBytes+n>4*1024*1024)return false;
 lt_session::Event event;auto &e=event.info;e.sequence=w.nextSequence++;e.generation=w.generation;
 e.kind=kind;e.packet=packet;e.request=request;e.exit_code=code;e.length=n;e.phase=w.snapshot.phase;
 e.peer_id_length=w.peer[0]?68:0;e.name_length=w.nameLength;std::memcpy(e.peer_id,w.peer,68);std::memcpy(e.name,w.name,w.nameLength);
 if(n)event.bytes.assign(p,p+n);w.events.push_back(std::move(event));w.eventBytes+=n;return true;
}
}
namespace lt_session {
bool Worker::emit(uint32_t kind,const uint8_t *p,uint32_t n,uint32_t packet,uint64_t request,int32_t code){
 std::lock_guard<std::mutex> lock(mutex);return append(*this,kind,p,n,packet,request,code);
}
bool Worker::fileEvent(uint64_t id,uint32_t state,uint32_t direction,uint64_t total,uint64_t done,const uint8_t *name,uint32_t length,int32_t code,uint32_t attribute){
 std::lock_guard<std::mutex> lock(mutex);
 snapshot.file_state=state;snapshot.file_error=code;
 if(state==4)++snapshot.file_sent;if(state==5)++snapshot.file_saved;if(state==7)++snapshot.file_failed;if(state==6||state==8)++snapshot.file_cancelled;if(state==4||state==5)snapshot.file_bytes+=done;
 // Coalesce unsent progress; terminal states are never hidden by old progress.
 if(state==3)for(auto it=events.rbegin();it!=events.rend();++it)if(it->info.kind==LT_MS_FILE&&it->info.transfer==id&&it->info.file_state==3){it->info.completed=done;return true;}
 if(!append(*this,LT_MS_FILE,name,length,0,0,code))return false;
 auto &e=events.back().info;e.transfer=id;e.file_state=state;e.direction=direction;e.total=total;e.completed=done;e.file_attribute=attribute;return true;
}
void Worker::sync(const lt_chat::ChatReport &r){
 std::lock_guard<std::mutex> lock(mutex);const auto previous=snapshot.phase;
 snapshot.generation=generation;snapshot.active=1;snapshot.phase=static_cast<uint32_t>(r.current);
 snapshot.last_success=static_cast<uint32_t>(r.lastSuccess);snapshot.ever_ready=r.everReady;
 snapshot.awaiting_trust=r.current==lt_chat::Stage::AwaitTrust;
 snapshot.received=r.stats.received;snapshot.delivered=r.stats.delivered;snapshot.pending=r.stats.pending;snapshot.timeouts=r.stats.timeouts;
 snapshot.datagrams=r.datagrams();snapshot.ignored=r.total(lt_chat::Disposition::Ignored);snapshot.rejected=r.total(lt_chat::Disposition::Rejected);
 snapshot.outcome_count=static_cast<uint32_t>(lt_chat::Outcome::Count);
 // Counts come from a copy-only reader; no clocks or state transitions.
 for(uint32_t i=0;i<snapshot.outcome_count;++i)snapshot.outcomes[i]=r.outcomeCount(static_cast<lt_chat::Outcome>(i));
 if(previous!=snapshot.phase)append(*this,LT_MS_PHASE,nullptr,0,0,0,0);
}
bool Worker::take(Command &out){
 std::lock_guard<std::mutex> lock(mutex);if(commands.empty())return false;
 commandBytes-=commands.front().bytes.size();out=std::move(commands.front());commands.pop_front();return true;
}
void Worker::loop(){
 for(;;){
  {std::unique_lock<std::mutex> lock(mutex);wake.wait(lock,[&]{return shutdown||connecting;});if(shutdown)break;}
  const auto start=nowMs();lt_chat::ChatReport report(options.reportPath);
  if(!report.prepare()){report.reason="report_write_failed";report.errorCode="report_write_failed";report.exit=1;}
  else run(*this,report,start);
  const auto code=report.finish(nowMs()-start,true);sync(report);
  {std::lock_guard<std::mutex> lock(mutex);
   // Terminal event is guaranteed even when UI backpressure ended the run.
   if(events.size()>=127||eventBytes>4*1024*1024-256){events.clear();eventBytes=0;}
   const auto reason=code==1?report.errorCode:report.reason;
   append(*this,LT_MS_CLOSED,reinterpret_cast<const uint8_t *>(reason),static_cast<uint32_t>(std::strlen(reason)),0,0,code);
   connecting=false;snapshot.active=0;snapshot.awaiting_trust=0;commands.clear();commandBytes=0;
  }
 }
}
int32_t create(const Options &options,LT_MSession **out){
 if(out)*out=nullptr;
 return guard([&]()->int32_t{
  if(!out||options.reportPath.empty()||options.displayName.empty())return LT_MS_ARGUMENT;
  auto worker=std::make_shared<Worker>(options);auto handle=std::make_unique<LT_MSession>();handle->worker=worker;
  std::thread([worker]{try{worker->loop();}catch(...){try{std::lock_guard<std::mutex> lock(worker->mutex);worker->events.clear();worker->eventBytes=0;worker->connecting=false;worker->snapshot.active=0;const char *why="session_internal_error";append(*worker,LT_MS_CLOSED,reinterpret_cast<const uint8_t *>(why),22,0,0,1);}catch(...){}}}).detach();*out=handle.release();return LT_MS_OK;
 });
}
int32_t note(LT_MSession *s,uint64_t generation,uint32_t kind){
 return guard([&]()->int32_t{
  if(!s||kind<InputEmpty||kind>HelpCommand)return LT_MS_ARGUMENT;
  auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
  if(!w.connecting||w.generation!=generation||w.stop.load())return LT_MS_BUSY;
  if(w.commands.size()>=64)return LT_MS_LIMIT;
  Command c(Command::Note);c.note=kind;w.commands.push_back(std::move(c));return LT_MS_OK;
 });
}
}
extern "C" int32_t LT_MSCreate(const uint8_t *path,uint32_t pn,const uint8_t *name,uint32_t nn,LT_MSession **out){
 if(out)*out=nullptr;
 return guard([&]()->int32_t{
  if(!text(path,pn,4096)||!text(name,nn,256)||!out)return LT_MS_ARGUMENT;
  lt_session::Options options;options.files=true;options.reportPath.assign(reinterpret_cast<const char *>(path),pn);options.displayName.assign(reinterpret_cast<const char *>(name),nn);
  return lt_session::create(options,out);
 });
}
extern "C" int32_t LT_MSConnect(LT_MSession *s,const uint8_t *ip,uint32_t n,uint64_t *gen){
 if(gen)*gen=0;
 return guard([&]()->int32_t{
  if(!s||!gen||!text(ip,n,15))return LT_MS_ARGUMENT;
  for(uint32_t i=0;i<n;++i)if((ip[i]<'0'||ip[i]>'9')&&ip[i]!='.')return LT_MS_ARGUMENT;
  auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
  if(w.connecting||w.shutdown)return LT_MS_BUSY;if(w.generation==UINT64_MAX)return LT_MS_LIMIT;
  w.target.assign(reinterpret_cast<const char *>(ip),n);w.commands.clear();w.events.clear();w.commandBytes=w.eventBytes=0;
  std::memset(w.peer,0,68);w.nameLength=0;w.snapshot={};w.snapshot.last_success=255;
  ++w.generation;w.snapshot.generation=w.generation;w.snapshot.active=1;w.stop=0;w.connecting=true;
  *gen=w.generation;w.wake.notify_one();return LT_MS_OK;
 });
}
extern "C" int32_t LT_MSTrust(LT_MSession *s,uint64_t gen,uint32_t accept){
 return guard([&]()->int32_t{
  if(!s||accept>1)return LT_MS_ARGUMENT;auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
  if(!w.connecting||w.generation!=gen||!w.snapshot.awaiting_trust||w.stop.load())return LT_MS_BUSY;
  if(w.commands.size()>=64)return LT_MS_LIMIT;
  w.commands.emplace_back(accept?lt_session::Command::Accept:lt_session::Command::Reject);w.snapshot.awaiting_trust=0;return LT_MS_OK;
 });
}
extern "C" int32_t LT_MSSend(LT_MSession *s,uint64_t gen,const uint8_t *p,uint32_t n,uint64_t *request){
 if(request)*request=0;
 return guard([&]()->int32_t{
  if(!s||!request||!p||!n||n>LT_CHAT_BODY||LT_ChatValidText(p,n))return LT_MS_ARGUMENT;
  auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
  if(!w.connecting||w.generation!=gen||w.snapshot.phase!=6||w.stop.load())return LT_MS_BUSY;
  if(w.commands.size()>=64||w.commandBytes+n>1024*1024||!w.nextRequest||w.nextRequest>=(uint64_t(1)<<63))return LT_MS_LIMIT;
  lt_session::Command c(lt_session::Command::Send);c.request=w.nextRequest++;c.bytes.assign(p,p+n);
  const auto id=c.request;w.commands.push_back(std::move(c));w.commandBytes+=n;*request=id;return LT_MS_OK;
 });
}
extern "C" int32_t LT_MSDisconnect(LT_MSession *s,uint64_t gen,uint32_t reason){
 return guard([&]()->int32_t{
 if(!s||reason>2)return LT_MS_ARGUMENT;auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
 if(!w.connecting||w.generation!=gen)return LT_MS_BUSY;w.stop=reason+1;return LT_MS_OK;

 });
}
extern "C" int32_t LT_MSStatus(const LT_MSession *s,LT_MSSnapshot *out){
 return guard([&]()->int32_t{
 if(out)*out={};if(!s||!out)return LT_MS_ARGUMENT;std::lock_guard<std::mutex> lock(s->worker->mutex);*out=s->worker->snapshot;return LT_MS_OK;

 });
}
extern "C" int32_t LT_MSPeek(const LT_MSession *s,LT_MSEvent *out,uint8_t *p,uint32_t cap,uint32_t *written){
 return guard([&]()->int32_t{
 if(out)*out={};if(written)*written=0;clear(p,cap);
 if(!s||!out||!written||(!p&&cap))return LT_MS_ARGUMENT;
 std::lock_guard<std::mutex> lock(s->worker->mutex);if(s->worker->events.empty())return LT_MS_EMPTY;
 const auto &event=s->worker->events.front();*written=event.info.length;
 if((p||cap)&&cap<*written)return LT_MS_BUFFER;*out=event.info;if(p&&*written)std::memcpy(p,event.bytes.data(),*written);return LT_MS_OK;

 });
}
extern "C" int32_t LT_MSConsume(LT_MSession *s,uint64_t seq){
 return guard([&]()->int32_t{
 if(!s)return LT_MS_ARGUMENT;auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
 if(w.events.empty()||w.events.front().info.sequence!=seq)return LT_MS_ARGUMENT;
 w.eventBytes-=w.events.front().bytes.size();w.events.pop_front();return LT_MS_OK;

 });
}
extern "C" int32_t LT_MSFile(LT_MSession *s,uint64_t gen,uint32_t op,uint64_t transfer,const uint8_t *path,uint32_t n,uint64_t *out){
 if(out)*out=0;return guard([&]()->int32_t{
  if(!s||!out||op<1||op>5)return LT_MS_ARGUMENT;
  if(op<=2||op==5){if(!text(path,n,4096)||path[0]!='/')return LT_MS_ARGUMENT;}else if(n||path)return LT_MS_ARGUMENT;
  auto &w=*s->worker;std::lock_guard<std::mutex> lock(w.mutex);
  if(!w.connecting||w.generation!=gen||w.snapshot.phase!=6||w.stop.load())return LT_MS_BUSY;
  if(w.commands.size()>=64||w.commandBytes+n>1024*1024||!w.nextRequest||w.nextRequest>=(uint64_t(1)<<63))return LT_MS_LIMIT;
  const lt_session::Command::Kind kinds[]={lt_session::Command::FileOffer,lt_session::Command::FileSave,lt_session::Command::FileCancel,lt_session::Command::FileReject,lt_session::Command::ImageOffer};
  lt_session::Command c(kinds[op-1]);c.request=(op==1||op==5)?w.nextRequest++:transfer;if(!c.request)return LT_MS_ARGUMENT;
  if(n)c.bytes.assign(path,path+n);auto id=c.request;w.commands.push_back(std::move(c));w.commandBytes+=n;*out=id;return LT_MS_OK;
 });
}
extern "C" void LT_MSFree(LT_MSession *s){
 try{
 if(!s)return;auto worker=s->worker;
 {std::lock_guard<std::mutex> lock(worker->mutex);worker->shutdown=true;worker->stop=2;worker->wake.notify_one();}delete s;
 }catch(...){ }
}
#ifdef LANTRANS_CHAT_TEST
extern "C" int32_t LT_MSTestCreate(const uint8_t *report,uint32_t rn,const uint8_t *store,uint32_t sn,const uint8_t *token,uint32_t tn,uint16_t bind,uint16_t target,uint64_t duration,LT_MSession **out){
 if(out)*out=nullptr;
 return guard([&]()->int32_t{if(!text(report,rn,4096)||!text(store,sn,4096)||!text(token,tn,68)||!bind||!target)return LT_MS_ARGUMENT;
  lt_session::Options o;o.files=true;o.reportPath.assign(reinterpret_cast<const char *>(report),rn);o.displayName="LanTrans Mac";o.testStore.assign(reinterpret_cast<const char *>(store),sn);o.testToken.assign(reinterpret_cast<const char *>(token),tn);o.testBind=bind;o.testTarget=target;o.duration=duration;o.testing=true;return lt_session::create(o,out);});
}
#endif
