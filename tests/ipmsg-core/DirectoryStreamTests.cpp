#include "CoreDirectoryStream.h"
#include <cassert>
#include <fstream>
#include <map>
#include <iostream>
#include <thread>
using lt_directory::Stream;
using Bytes=std::vector<uint8_t>;
static Bytes frame(const std::string &body){std::string s="0000:"+body;char n[5];snprintf(n,sizeof(n),"%04x",unsigned(s.size()));s.replace(0,4,n);return Bytes(s.begin(),s.end());}
static void append(Bytes &a,const Bytes &b){a.insert(a.end(),b.begin(),b.end());}
static bool feed(Stream &s,const Bytes &wire,unsigned width=65536){size_t at=0;while(at<wire.size()){Stream::Event e;uint32_t n=uint32_t(std::min<size_t>(width,wire.size()-at));if(s.feed(wire.data()+at,n,e)){assert(e.kind==Stream::None&&e.consumed==0&&!e.body);return false;}assert(e.consumed&&e.consumed<=n);at+=e.consumed;}return true;}
int main(){
 std::ifstream input("tests/protocol/directory-header-reference.txt");assert(input);std::map<std::string,Bytes> reference;std::string line;
 while(std::getline(input,line)){if(line.empty()||line[0]=='#')continue;auto sep=line.find(' ');Bytes b;for(size_t i=sep+1;i<line.size();i+=2)b.push_back(uint8_t(std::stoul(line.substr(i,2),nullptr,16)));reference[line.substr(0,sep)]=b;}
 // Independent caller threads must not borrow/wait on the Facade actor.
 std::vector<std::thread> workers;
 for(unsigned t=0;t<8;t++)workers.emplace_back([&]{for(unsigned i=0;i<32;i++){LT_ICDirectoryHeader h{};const auto &b=reference.at("large64.header");assert(!LT_ICDirectoryHeaderRead(b.data(),uint32_t(b.size()),&h)&&h.size==UINT64_C(0x100000001));}});
 for(auto &worker:workers)worker.join();
 Bytes tree;
 for(auto name:{"root.header","nested.header","regular17.header","regular17.body-example","regular0.header","retparent.header","empty-directory.header","retparent-times.header","retparent.header"})append(tree,reference.at(name));
 for(unsigned width:{1u,2u,3u,4u,7u,31u,257u,65536u}){Stream s("目录 资料 👋");assert(feed(s,tree,width)&&s.state()==Stream::RootClosed&&!s.finish()&&s.state()==Stream::Complete&&!s.finish());}
 // Every premature end fails permanently, including exact header/body boundaries.
 for(size_t n=0;n<tree.size();++n){Stream s("目录 资料 👋");Bytes prefix(tree.begin(),tree.begin()+n);assert(feed(s,prefix,3));assert(s.finish()&&s.state()==Stream::Failed);Stream::Event e;assert(s.feed(tree.data(),1,e)&&e.kind==Stream::None);}
 auto invalid=[&](const Bytes &wire){Stream s("目录 资料 👋");assert(!feed(s,wire,7)||s.finish());assert(s.state()==Stream::Failed);};
 invalid(reference.at("regular0.header"));invalid(reference.at("retparent.header"));invalid(frame("other:0:2:"));
 Bytes duplicate=reference.at("root.header");append(duplicate,reference.at("regular0.header"));append(duplicate,reference.at("regular0.header"));invalid(duplicate);
 // Original colon normalization collision must not alias two entries.
 duplicate=reference.at("root.header");append(duplicate,frame("a::b:0:1:"));append(duplicate,frame("a_b:0:1:"));invalid(duplicate);
 auto trailing=tree;trailing.push_back('x');invalid(trailing);
 Stream s("目录 资料 👋");assert(feed(s,tree));Stream::Event e;uint8_t extra=1;assert(s.feed(&extra,1,e)&&e.kind==Stream::None&&s.state()==Stream::Failed);
 Bytes deep=reference.at("root.header");for(unsigned i=0;i<Stream::MaxDepth;i++)append(deep,reference.at("nested.header"));invalid(deep);
 // Old 4096 boundary and real-case scale must all finish, no entry ceiling.
 for(unsigned count:{4094u,4095u,4096u,53852u,60000u}){Bytes many=reference.at("root.header");for(unsigned i=0;i<count;i++)append(many,frame("f"+std::to_string(i)+":0:1:"));append(many,reference.at("retparent.header"));Stream large("目录 资料 👋");assert(feed(large,many)&&!large.finish()&&large.entries()==uint64_t(count)+1);}
 Stream truncated("目录 资料 👋");assert(feed(truncated,reference.at("root.header")));assert(truncated.finish()&&truncated.error()==14);
 Stream badHeader("目录 资料 👋");assert(!feed(badHeader,frame("bad:0:0:"))&&badHeader.error()==13);
 Stream tooDeep("目录 资料 👋");assert(!feed(tooDeep,deep)&&tooDeep.error()==15);
 Stream dup("目录 资料 👋");assert(!feed(dup,duplicate)&&dup.error()==16);
 Bytes over=reference.at("root.header");append(over,frame("big:1000000001:1:"));invalid(over);
 // Exact64GiB budget: announced without buffering/allocating its body.
 Stream budget("目录 资料 👋");assert(feed(budget,reference.at("root.header")));assert(feed(budget,frame("big:1000000000:1:")));uint8_t chunk=0;assert(!budget.feed(&chunk,1,e)&&e.kind==Stream::Body&&e.announced==Stream::MaxBytes&&e.completed==1&&e.remaining==Stream::MaxBytes-1);assert(budget.finish());
 Stream cancelled("目录 资料 👋");assert(feed(cancelled,Bytes(tree.begin(),tree.begin()+3)));cancelled.cancel();assert(cancelled.state()==Stream::Cancelled&&cancelled.feed(tree.data(),1,e)&&e.kind==Stream::None&&cancelled.finish()&&cancelled.state()==Stream::Cancelled);
 Stream huge("目录 资料 👋");assert(huge.feed(&extra,Stream::MaxFeed+1,e)&&huge.state()==Stream::Failed); // rejects length before reading
 Stream binary("目录 资料 👋");Bytes mixed=reference.at("root.header");append(mixed,reference.at("regular17.header"));Bytes opaque(17,0);opaque[0]='0';opaque[1]='0';opaque[2]='0';opaque[3]='b';opaque[4]=':';append(mixed,opaque);append(mixed,reference.at("retparent.header"));assert(feed(binary,mixed,1)&&!binary.finish());
 std::cout<<"PASS incremental original-header directory stream: actual Windows header composition, all truncations/EOF, body opacity, root/layer/duplicate/normalization/depth/entry/64GiB limits, cancellation and terminal rejection; no filesystem/network\n";
}
