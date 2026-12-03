#pragma once
#include "TransferDiagnostics.h"
#include <map>

// A verified file offer is the authority for that offer's crypto capabilities.
// It never overwrites the persistent legacy suite, and chat EC cannot downgrade
// or expand it. Keep the verified key/source and a bounded offer lifetime.
namespace lt_file_caps {
inline bool TakeAttempt(std::map<int,unsigned> &attempts,int id){
    auto &count=attempts[id];if(count>=2)return false;++count;return true;
}
inline bool SameSource(HostSub &a,HostSub &b){return IsSameHost(&a,&b)&&a.addr==b.addr&&a.portNo==b.portNo;}
inline bool SameKey(const PubKey &a,const PubKey &b){
    auto &x=const_cast<PubKey&>(a);auto &y=const_cast<PubKey&>(b);
    return x.KeyLen()==y.KeyLen()&&x.Exponent()==y.Exponent()&&x.KeyLen()==256&&
        !memcmp(x.Key(),y.Key(),256);
}
inline bool Complete(uint32_t capa){return (capa&0x40900004)==0x40900004;}
inline bool LegacyReplyMatches(Host *host,HostSub &source,const BYTE *key,int length,int exponent){
    return host&&SameSource(host->hostSub,source)&&length==256&&host->pubKey.KeyLen()==length&&
        host->pubKey.Exponent()==exponent&&!memcmp(host->pubKey.Key(),key,length);
}
inline bool Prepare(MsgBuf &offer,Host *host,PubKey &prepared){
    if(!host||!SameSource(offer.hostSub,host->hostSub)||
        !offer.knownFileSource||!offer.fileCapabilityEpoch||host->fileCapabilityEpoch==UINT64_MAX||offer.fileCapabilityEpoch!=host->fileCapabilityEpoch||
        offer.decMode!=MsgBuf::DEC_OK||offer.signMode!=MsgBuf::SIGN_OK||
        GET_MODE(offer.command)!=IPMSG_SENDMSG||!offer.ipdict.has_key(IPMSG_FILE_KEY))return false;
    int64 ec=0,e=0;DynBuf modulus;
    if(!offer.ipdict.get_int(IPMSG_ENCCAPA_KEY,&ec)||ec<0||ec>UINT32_MAX||
        !offer.ipdict.get_int(IPMSG_PUB_E_KEY,&e)||e!=host->pubKey.Exponent()||
        !offer.ipdict.get_bytes(IPMSG_PUB_N_KEY,&modulus)||modulus.UsedSize()!=256||host->pubKey.KeyLen()!=256)return false;
    for(int i=0;i<256;i++)if(modulus.Buf()[i]!=host->pubKey.Key()[255-i])return false;
    lt_transfer::Record(lt_transfer::Authenticated,offer.packetNo,0,offer.command,0,
        host->hostStatus,host->pubKey.Capa(),uint32_t(ec));
    if(!Complete(uint32_t(ec)))return false;
    prepared=host->pubKey;prepared.SetCapa(uint32_t(ec));
    lt_transfer::Record(lt_transfer::Prepared,offer.packetNo,0,offer.command,0,host->hostStatus,
        host->pubKey.Capa(),uint32_t(ec),uint32_t(ec),host->pubKey.Capa(),uint32_t(ec));return true;
}
inline bool Current(MsgBuf &offer,Host *host,PubKey &prepared,uint64_t created,uint64_t now,bool cancelled=false){
    return !cancelled&&created&&now>=created&&now-created<120000&&host&&host->active&&
        offer.fileCapabilityEpoch==host->fileCapabilityEpoch&&SameSource(offer.hostSub,host->hostSub)&&SameKey(prepared,host->pubKey)&&
        (host->hostStatus&IPMSG_CAPFILEENCOPT)&&Complete(prepared.Capa());
}
}
