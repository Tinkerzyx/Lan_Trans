#include "DiscoveryInternal.h"
#include <algorithm>
#include <array>
#include <limits>
#include <new>
namespace {
struct Peer {
    LT_DContact contact = {};
    uint64_t last_challenge=0, last_entry_reply=0, last_notify_reply=0;
    bool challenged=false, entry_replied=false, notify_replied=false;
    uint32_t entry_packet=0, notify_packet=0;
};
}
struct LT_Discovery {
    std::array<uint8_t,68> local = {};
    std::array<Peer,LT_D_CONTACTS> peers = {};
    std::array<LT_DEndpoint,LT_D_TARGETS> targets = {};
    std::array<LT_DAction,LT_D_ACTIONS> actions = {};
    uint32_t count=0, target_count=0, action_count=0;
    uint64_t now=0, next=0, dropped=0;
    bool timer=true;
};
namespace {
void schedule(LT_Discovery &s, uint64_t delay) {
    s.timer=delay<=UINT64_MAX-s.now;
    if (s.timer) s.next=s.now+delay;
}
void queue(LT_Discovery &s, uint32_t mode, const LT_DEndpoint *endpoint) {
    LT_DAction action = {}; action.mode=mode; action.broadcast=endpoint ? 0u:1u;
    if (endpoint) action.endpoint=*endpoint;
    for (uint32_t i=0; i<s.action_count; ++i) {
        const auto &a=s.actions[i];
        if (a.mode==mode && a.broadcast==action.broadcast && lt_discovery::same(a.endpoint,action.endpoint)) return;
    }
    if (s.action_count==LT_D_ACTIONS) { if (s.dropped<UINT64_MAX) ++s.dropped; return; }
    s.actions[s.action_count++]=action;
}
void refresh(LT_Discovery &s) {
    queue(s,1,nullptr);
    std::array<LT_DEndpoint,LT_D_TARGETS> unique = {}; uint32_t count=0;
    auto add=[&](const LT_DEndpoint &e) {
        for (uint32_t i=0;i<count;++i) if (lt_discovery::same(unique[i],e)) return;
        if (count<LT_D_TARGETS) { unique[count++]=e; queue(s,1,&e); }
    };
    for (uint32_t i=0;i<s.target_count;++i) add(s.targets[i]);
    for (uint32_t i=0;i<s.count && count<LT_D_TARGETS;++i) add(s.peers[i].contact.profile.source);
    schedule(s,10000);
}
bool advance(LT_Discovery &s, uint64_t now) { if (now<s.now) return false; s.now=now; return true; }
}
extern "C" {
int32_t LT_DValidEvent(const LT_DEvent *e) {
    if (!e || e->mode<1 || e->mode>4 || !lt_discovery::token(e->token,68) ||
        !lt_discovery::endpoint(e->source) || !lt_discovery::text(e->name,e->name_length) ||
        !lt_discovery::text(e->host,e->host_length)) return LT_D_INVALID;
    return LT_D_OK;
}
int32_t LT_DCreate(const uint8_t *token, uint32_t n, uint64_t start, LT_Discovery **out) {
    if (out) *out=nullptr;
    if (!out || !lt_discovery::token(token,n)) return LT_D_INVALID;
    auto *s=new(std::nothrow) LT_Discovery;
    if (!s) return LT_D_MEMORY;
    std::copy(token,token+68,s->local.begin()); s->now=start; schedule(*s,1500); *out=s; return LT_D_OK;
}
void LT_DFree(LT_Discovery *s) { delete s; }
int32_t LT_DReceive(LT_Discovery *s, const LT_DEvent *e, uint64_t now) {
    if (!s || LT_DValidEvent(e)) return LT_D_INVALID;
    if (std::memcmp(e->token,s->local.data(),68)==0) return LT_D_IGNORED;
    if (now<s->now) return LT_D_CLOCK;
    uint32_t index=0;
    while (index<s->count && std::memcmp(s->peers[index].contact.profile.token,e->token,68)) ++index;
    if (e->mode==2) {
        if (index==s->count || !lt_discovery::same(s->peers[index].contact.profile.source,e->source)) return LT_D_IGNORED;
        s->now=now; s->peers[index].contact.online=0; return LT_D_OK;
    }
    if (index==s->count) {
        if (s->count==LT_D_CONTACTS) return LT_D_LIMIT;
        auto &c=s->peers[index].contact;
        std::memcpy(c.device_id,"device-",7); std::memcpy(c.device_id+7,e->token+4,64); ++s->count;
    }
    s->now=now;
    auto &p=s->peers[index]; p.contact.profile=*e; p.contact.online=1; p.contact.last_seen_ms=now;
    if (e->mode==3) {
        if (!p.challenged || now-p.last_challenge>=10000) {
            queue(*s,1,&e->source); p.last_challenge=now; p.challenged=true;
        }
    } else {
        bool &replied=e->mode==1 ? p.entry_replied:p.notify_replied;
        uint64_t &last=e->mode==1 ? p.last_entry_reply:p.last_notify_reply;
        uint32_t &packet=e->mode==1 ? p.entry_packet:p.notify_packet;
        if (!replied || (e->packet!=packet && now-last>=1000)) {
            queue(*s,3,&e->source); replied=true; last=now; packet=e->packet;
        }
    }
    return LT_D_OK;
}
int32_t LT_DTick(LT_Discovery *s, uint64_t now) {
    if (!s) return LT_D_INVALID;
    if (!advance(*s,now)) return LT_D_CLOCK;
    for (uint32_t i=0;i<s->count;++i) {
        auto &c=s->peers[i].contact;
        if (c.online && now-c.last_seen_ms>=45000) c.online=0;
    }
    if (s->timer && now>=s->next) refresh(*s);
    return LT_D_OK;
}
int32_t LT_DRefresh(LT_Discovery *s, uint64_t now) {
    if (!s) return LT_D_INVALID;
    if (!advance(*s,now)) return LT_D_CLOCK;
    refresh(*s); return LT_D_OK;
}
int32_t LT_DTarget(LT_Discovery *s, const LT_DEndpoint *e) {
    if (!s || !e || !lt_discovery::endpoint(*e)) return LT_D_INVALID;
    for (uint32_t i=0;i<s->target_count;++i) if (lt_discovery::same(s->targets[i],*e)) return LT_D_OK;
    if (s->target_count==LT_D_TARGETS) return LT_D_LIMIT;
    s->targets[s->target_count++]=*e; return LT_D_OK;
}
int32_t LT_DGet(const LT_Discovery *s, uint32_t i, LT_DContact *out) {
    if (out) *out={};
    if (!s || !out) return LT_D_INVALID;
    if (i>=s->count) return LT_D_MISSING;
    *out=s->peers[i].contact; return LT_D_OK;
}
int32_t LT_DStatus(const LT_Discovery *s, LT_DStats *out) {
    if (out) *out={};
    if (!s || !out) return LT_D_INVALID;
    *out={s->count,s->target_count,s->action_count,s->dropped,s->now}; return LT_D_OK;
}
int32_t LT_DDrain(LT_Discovery *s, LT_DAction *out, uint32_t cap, uint32_t *n) {
    if (n) *n=0;
    if (!s || !n || (!out && cap)) return LT_D_INVALID;
    if (!out && !cap) { *n=s->action_count; return LT_D_OK; }
    const uint32_t count=std::min(cap,s->action_count);
    if (!count) return LT_D_OK;
    std::copy(s->actions.begin(),s->actions.begin()+count,out);
    std::move(s->actions.begin()+count,s->actions.begin()+s->action_count,s->actions.begin());
    s->action_count-=count; *n=count; return LT_D_OK;
}
}
