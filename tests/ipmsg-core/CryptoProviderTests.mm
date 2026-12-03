#import <Cocoa/Cocoa.h>
#import "CryptoManager.h"
#include "CoreProviders.h"
#include "LanTransIPCore.h"
#include "platform/macos/ChatStore.h"
#include "shared/engine/IPDict.h"
#include <algorithm>
#include <array>
#include <cstring>
#include <filesystem>
#include <iostream>
#include <memory>
#include <vector>
#include <cstdlib>
using Bytes=std::vector<uint8_t>;
using Provider=std::unique_ptr<LT_ICProviders,decltype(&LT_ICProvidersFree)>;
static void check(bool ok,const char *message){if(!ok){std::cerr<<"FAIL "<<message<<'\n';std::exit(1);}}
static const uint8_t *bytesOf(const std::string &s){return reinterpret_cast<const uint8_t *>(s.data());}
static Bytes publicKey(LT_ICProviders *p){uint32_t n=0;check(LT_ICProvidersPublicKey(p,nullptr,0,&n)==LT_IC_BUFFER,"Public key query");Bytes b(n);check(!LT_ICProvidersPublicKey(p,b.data(),n,&n),"Public key copy");return b;}
static Provider make(const std::string &path){LT_ICProviders *p=nullptr;const char *reason=nullptr;check(!LT_ICProvidersCreateTest(bytesOf(path),static_cast<uint32_t>(path.size()),&p,&reason),"Existing isolated Store provider");return Provider(p,LT_ICProvidersFree);}
static lt_chat::Key generate(){LT_CKey *p=nullptr;check(!LT_MacCryptoKeyGenerate(&p),"Ephemeral peer key");return lt_chat::Key(p,LT_MacCryptoKeyFree);}
static lt_chat::Key import(const Bytes &der){LT_CKey *p=nullptr;check(!LT_MacCryptoKeyImport(der.data(),static_cast<uint32_t>(der.size()),0,&p),"Public key import");return lt_chat::Key(p,LT_MacCryptoKeyFree);}
static Bytes frame(){LT_IPContainer *d=nullptr;check(!LT_IPCreate(LT_IP_DICT,&d),"Frame builder");const char *body="isolated provider frame";
 check(!LT_IPPutBytes(d,bytesOf("BODY"),4,reinterpret_cast<const uint8_t *>(body),static_cast<uint32_t>(std::strlen(body))),"Frame body");
 uint32_t n=0;check(!LT_IPPack(d,LT_IP_FRAME,nullptr,0,&n),"Frame query");Bytes b(n);check(!LT_IPPack(d,LT_IP_FRAME,b.data(),n,&n),"Frame copy");LT_IPFree(d);return b;}
static Bytes badSignature(const Bytes &input){
 LT_IPContainer *d=nullptr;uint32_t n=0,index=0;LT_IPBytes k{},v{};
 check(!LT_IPParse(input.data(),static_cast<uint32_t>(input.size()),LT_IP_FRAME,&d,&n) && n==input.size(),"Parse signed frame");
 check(!LT_IPFind(d,bytesOf("SIGN"),4,&index) && !LT_IPEntry(d,index,&k,&v) && v.length==256,"Locate full signature");
 Bytes damaged(v.data,v.data+v.length);damaged[0]^=1;
 check(!LT_IPPutBytes(d,bytesOf("SIGN"),4,damaged.data(),256),"Mutate signature only");
 check(!LT_IPPack(d,LT_IP_FRAME,nullptr,0,&n),"Tampered size");Bytes result(n);
 check(!LT_IPPack(d,LT_IP_FRAME,result.data(),n,&n),"Tampered frame");LT_IPFree(d);return result;
}
static int32_t transform(LT_ICProviders *p,uint32_t operation,const std::string &peer,const Bytes &der,const Bytes &input,Bytes &output){
 output.assign(60000,0xa5);uint32_t n=0;auto status=LT_ICProvidersTransform(p,operation,peer.empty()?nullptr:bytesOf(peer),static_cast<uint32_t>(peer.size()),der.empty()?nullptr:der.data(),static_cast<uint32_t>(der.size()),input.data(),static_cast<uint32_t>(input.size()),output.data(),static_cast<uint32_t>(output.size()),&n);
 if(status!=LT_IC_OK){check(n==0 && std::all_of(output.begin(),output.end(),[](uint8_t b){return b==0;}),"Failure clears all output/length");output.clear();}else output.resize(n);return status;
}
int main(){@autoreleasepool{
 bool blocked=false;@try{(void)[CryptoManager sharedManager];}@catch(NSException *e){blocked=[e.name isEqualToString:@"LTIPLegacyCryptoDisabled"];}
 check(blocked && ![[CryptoManager new] startup],"Legacy singleton and direct startup cannot open old key storage");
 char scratch[]="/tmp/lantrans-provider-crypto.XXXXXX";check(mkdtemp(scratch)!=nullptr,"Private test root");char *canonical=realpath(scratch,nullptr);check(canonical,"Canonical root");std::string root(canonical);free(canonical);
 const auto path=root+"/store";auto p=make(path);auto own=publicKey(p.get());auto ownPublic=import(own);auto peerPrivate=generate();auto peerDer=lt_chat::exportPublic(peerPrivate.get());auto changedPrivate=generate();auto changedDer=lt_chat::exportPublic(changedPrivate.get());
 const std::string token="LT3-"+std::string(64,'b'),ownToken="LT3-"+std::string(64,'a');
 std::array<uint8_t,64> digest{};uint32_t state=99,n=0;
 check(LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),&state,nullptr,0,&n)==LT_IC_BUFFER && n==64 && state==0,"Unknown key query does not grant trust");
 check(!LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),&state,digest.data(),64,&n) && state==0,"Read-only unknown fingerprint");
 check(std::string(reinterpret_cast<char *>(digest.data()),64)==lt_chat::fingerprint(peerDer),"Existing Store fingerprint format reused");
 check(!std::filesystem::exists(path+"/trust/"+std::string(64,'b')+".der"),"Read-only check cannot create a pin");
 auto plain=frame();Bytes output;
 check(transform(p.get(),LT_IC_VERIFY,token,peerDer,plain,output)==LT_IC_NOT_READY,"Unknown peer cannot verify/decrypt using offered key");
 check(transform(p.get(),LT_IC_SEAL,token,peerDer,plain,output)==LT_IC_NOT_READY,"Unknown peer cannot receive sealed output");
 auto wrong=digest;wrong[0]=wrong[0]=='a'?'b':'a';check(LT_ICProvidersConfirmPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),wrong.data(),64)==LT_IC_ARGUMENT,"Wrong displayed fingerprint cannot pin");
 check(!LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),&state,digest.data(),64,&n) && state==0,"Failed confirmation leaves trust unknown");
 check(!LT_ICProvidersConfirmPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),digest.data(),64),"Explicit exact fingerprint confirmation");
 check(!LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),&state,digest.data(),64,&n) && state==1,"Pin checked from existing Store");
 check(LT_ICProvidersCheckPeer(p.get(),bytesOf(ownToken),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),&state,digest.data(),64,&n)==LT_IC_ARGUMENT,"Own token cannot be trusted as peer");
 check(LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,own.data(),static_cast<uint32_t>(own.size()),&state,digest.data(),64,&n)==LT_IC_ARGUMENT,"Own public key cannot become peer fallback");
 check(LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,changedDer.data(),static_cast<uint32_t>(changedDer.size()),&state,digest.data(),64,&n)==LT_IC_ERROR && state==0 && n==0 && std::all_of(digest.begin(),digest.end(),[](uint8_t b){return b==0;}),"Changed pin fails closed");
 auto changedDigest=lt_chat::fingerprint(changedDer);check(LT_ICProvidersConfirmPeer(p.get(),bytesOf(token),68,changedDer.data(),static_cast<uint32_t>(changedDer.size()),bytesOf(changedDigest),64)==LT_IC_ERROR,"Even confirmed replacement cannot silently overwrite pin");
 uint32_t needed=0;check(LT_ICProvidersTransform(p.get(),LT_IC_SIGN,nullptr,0,nullptr,0,plain.data(),static_cast<uint32_t>(plain.size()),nullptr,0,&needed)==LT_IC_BUFFER && needed>0,"Signature capacity query");
 Bytes signedOwn;check(!transform(p.get(),LT_IC_SIGN,"",{},plain,signedOwn),"Sign with the same Store-owned private key");
 std::array<uint8_t,60000> buffer{};check(!LT_CVerify(ownPublic.get(),signedOwn.data(),static_cast<uint32_t>(signedOwn.size()),buffer.data(),60000,&n),"Existing crypto validates provider signature");
 check(!LT_CSign(peerPrivate.get(),plain.data(),static_cast<uint32_t>(plain.size()),buffer.data(),60000,&n),"Independent peer signature");Bytes signedPeer(buffer.begin(),buffer.begin()+n);
 check(!transform(p.get(),LT_IC_VERIFY,token,peerDer,signedPeer,output),"Verify pinned peer through provider");
 std::array<uint8_t,8> tiny;tiny.fill(0xa5);needed=0;
 check(LT_ICProvidersTransform(p.get(),LT_IC_VERIFY,bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),signedPeer.data(),static_cast<uint32_t>(signedPeer.size()),tiny.data(),8,&needed)==LT_IC_BUFFER && needed>8 && std::all_of(tiny.begin(),tiny.end(),[](uint8_t b){return b==0;}),"Short verified output reports exact size without partial bytes");
 auto broken=badSignature(signedPeer);
 needed=77;check(LT_ICProvidersTransform(p.get(),LT_IC_VERIFY,bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),broken.data(),static_cast<uint32_t>(broken.size()),nullptr,0,&needed)==LT_IC_ERROR && needed==0,"Capacity query still authenticates signature");
 check(transform(p.get(),LT_IC_VERIFY,token,peerDer,broken,output)==LT_IC_ERROR,"Tampered signature clears output");
 Bytes sealed;check(!transform(p.get(),LT_IC_SEAL,token,peerDer,plain,sealed),"Seal using own Store key and exact pinned peer");
 check(!LT_COpen(peerPrivate.get(),ownPublic.get(),sealed.data(),static_cast<uint32_t>(sealed.size()),buffer.data(),60000,&n) && Bytes(buffer.begin(),buffer.begin()+n)==signedOwn,"Existing peer crypto opens provider envelope");
 check(!LT_CSeal(peerPrivate.get(),ownPublic.get(),plain.data(),static_cast<uint32_t>(plain.size()),buffer.data(),60000,&n),"Independent inbound envelope");Bytes inbound(buffer.begin(),buffer.begin()+n);
 check(!transform(p.get(),LT_IC_OPEN,token,peerDer,inbound,output) && output==signedPeer,"Provider opens only after pinned peer verification");
 inbound[inbound.size()/2]^=1;check(transform(p.get(),LT_IC_OPEN,token,peerDer,inbound,output)==LT_IC_ERROR,"Corrupt envelope has generic failure and no plaintext");
 p.reset();p=make(path);check(publicKey(p.get())==own,"Reopen reuses same Store private key");
 check(!LT_ICProvidersCheckPeer(p.get(),bytesOf(token),68,peerDer.data(),static_cast<uint32_t>(peerDer.size()),&state,digest.data(),64,&n) && state==1,"Existing Store pin survives reopen");
 p.reset();std::filesystem::remove_all(root);
 std::cout<<"PASS B3A provider: same Store key/pin persistence, explicit fingerprint, unknown/changed/self rejection, sign/verify/seal/open reuse, tamper output clearing, legacy startup blocked; offline only\n";
}return 0;}
