#include "platform/macos/MacFiles.h"
#include "platform/macos/MacCrypto.h"
#include <cassert>
#include <fstream>
#include <map>
#include <vector>
#include <string>
#include <iostream>
using Bytes=std::vector<uint8_t>;
static std::map<std::string,Bytes> load(const char *path){std::ifstream f(path);assert(f.good());std::map<std::string,Bytes> out;std::string line;while(std::getline(f,line)){if(line.empty()||line[0]=='#')continue;auto at=line.find(' ');assert(at!=std::string::npos);auto text=line.substr(at+1);assert(text.size()%2==0);Bytes b;for(size_t i=0;i<text.size();i+=2)b.push_back(uint8_t(std::stoul(text.substr(i,2),nullptr,16)));out.emplace(line.substr(0,at),b);}return out;}
int main(){
 auto keys=load("tests/protocol/crypto-test-keys.txt"),vectors=load("tests/protocol/windows-request-branch-reference.txt");
 LT_CKey *own=nullptr,*peer=nullptr;auto a=keys.at("recipient.private_der"),b=keys.at("sender.public_der");
 assert(!LT_MacCryptoKeyImport(a.data(),uint32_t(a.size()),1,&own));assert(!LT_MacCryptoKeyImport(b.data(),uint32_t(b.size()),0,&peer));
 std::string identity="LT3-"+std::string(64,'a');
 for(auto name:{"base64.60","base64.62","hex.60","hex.62","audit.fresh","audit.fresh-hex","audit.repaired","audit.stale-key","audit.stale-presence","audit.no-utf8"}){
  auto wire=vectors.at(std::string(name)+".wire");uint32_t stage=0;LT_FRequest request{};lt_files::Trace observed{};
  auto result=lt_files::testRequest(wire.data(),uint32_t(wire.size()),own,peer,identity,stage,&request,&observed);
  assert(observed.packet==0x12345678);
  if(std::string(name)=="audit.stale-key")assert(observed.command==0xc00062&&observed.suite==0x40100004);
  if(std::string(name)=="audit.fresh")assert(observed.command==0xc00862&&observed.suite==0x41900004);
  bool denied=std::string(name).find("stale-")!=std::string::npos||std::string(name)=="audit.no-utf8";
  if(denied){assert(result&&stage==lt_files::RequestOuterRejected);assert(!request.offer&&!request.packet);}
  else {assert(!result);assert(request.offer==0x34567890&&request.file_id==0x123&&request.packet==0x12345678);
   LT_FGrant grant{};assert(!LT_FGrantBegin(&grant,1,1,request.offer,request.file_id,1));assert(!LT_FGrantAuthorize(&grant,&request,1,1,2));assert(LT_FGrantAuthorize(&grant,&request,1,1,3));}
  std::cout<<"PASS actual Windows vector "<<name<<(denied?" -> outer rejection":" -> production Mac parser + one-use grant")<<"\n";
 }
 LT_MacCryptoKeyFree(own);LT_MacCryptoKeyFree(peer);
}
