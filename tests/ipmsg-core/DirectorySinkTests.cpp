#include "CoreDirectorySink.h"
#include <filesystem>
#include <fstream>
#include <cassert>
#include <iostream>
#include <map>
namespace fs=std::filesystem;
using Bytes=std::vector<uint8_t>;
static void add(Bytes&a,const Bytes&b){a.insert(a.end(),b.begin(),b.end());}
static bool feed(lt_directory::Sink&s,const Bytes&b,unsigned width=7){for(size_t at=0;at<b.size();){auto n=unsigned(std::min<size_t>(width,b.size()-at));if(!s.feed(b.data()+at,n))return false;at+=n;}return true;}
static std::string read(const fs::path&p){std::ifstream f(p,std::ios::binary);return std::string(std::istreambuf_iterator<char>(f),{});}
static void clean(const fs::path&p){for(auto &entry:fs::directory_iterator(p))assert(entry.path().filename().string().find(".LanTrans-dir-")!=0);}
int main(){
 char temp[]="/tmp/lantrans-directory-sink.XXXXXX";assert(mkdtemp(temp));char *canonical=realpath(temp,nullptr);assert(canonical);fs::path root=canonical;free(canonical);
 std::map<std::string,Bytes> fields;std::ifstream in("tests/protocol/directory-header-reference.txt");assert(in);std::string line;
 while(std::getline(in,line)){if(line.empty()||line[0]=='#')continue;auto sep=line.find(' ');Bytes b;for(auto i=sep+1;i<line.size();i+=2)b.push_back(uint8_t(std::stoul(line.substr(i,2),nullptr,16)));fields[line.substr(0,sep)]=b;}
 Bytes tree;for(auto name:{"root.header","nested.header","regular17.header","regular17.body-example","regular0.header","retparent.header","empty-directory.header","retparent.header","retparent.header"})add(tree,fields.at(name));
 for(unsigned width:{1u,7u,65536u}){
  auto target=root/("saved-"+std::to_string(width));lt_directory::Sink sink(target.string(),"目录 资料 👋");assert(feed(sink,tree,width));assert(!fs::exists(target));assert(sink.finish()&&sink.committed()&&sink.finish());
  assert(read(target/"嵌套"/"中文 文件.bin")=="directory fixture");assert(fs::file_size(target/"嵌套"/"zero.bin")==0&&fs::is_empty(target/"空目录"));clean(root);
 }
 // Fixed actual original Mac producer export, independently replayed to disk.
 {std::ifstream capture("tests/protocol/macos-directory-stream-reference.txt");assert(capture);std::string row;Bytes actual;while(std::getline(capture,row)){if(row.empty()||row[0]=='#')continue;auto sep=row.find(' ');assert(row.substr(0,sep)=="tree.stream");for(size_t i=sep+1;i<row.size();i+=2)actual.push_back(uint8_t(std::stoul(row.substr(i,2),nullptr,16)));}assert(!actual.empty());
  auto target=root/"mac-export";lt_directory::Sink sink(target.string(),"目录 资料 👋");assert(feed(sink,actual,3)&&sink.finish());assert(read(target/"嵌套"/"中文 文件.bin")=="directory fixture"&&read(target/"a_b.bin")=="colon"&&fs::is_empty(target/"嵌套"/"empty")&&fs::file_size(target/"zero.bin")==0);clean(root);
 }
 // Actual Windows SendDirFile capture, not a header-composed test tree.
 {std::ifstream capture("tests/protocol/windows-directory-stream-reference.txt");assert(capture);std::string row;Bytes actual;while(std::getline(capture,row)){if(row.rfind("tree.stream ",0)!=0)continue;for(size_t i=12;i<row.size();i+=2)actual.push_back(uint8_t(std::stoul(row.substr(i,2),nullptr,16)));}assert(actual.size()==66053);
  for(unsigned width:{3u,4096u,65536u}){auto target=root/("windows-export-"+std::to_string(width));lt_directory::Sink sink(target.string(),"目录 资料 👋");assert(feed(sink,actual,width)&&sink.finish());assert(sink.total()==65575&&sink.completed()==65575);
   assert(read(target/"嵌套"/"中文 文件.bin")=="directory fixture"&&read(target/"表情 👋.txt")=="emoji"&&fs::is_empty(target/"嵌套"/"empty")&&fs::file_size(target/"zero.bin")==0);
   auto chunks=read(target/"嵌套"/"chunks.bin");assert(chunks.size()==65553);for(size_t n=0;n<chunks.size();++n)assert(uint8_t(chunks[n])==uint8_t(n*37+11));unsigned count=0;for(const auto &entry:fs::recursive_directory_iterator(target)){(void)entry;++count;}assert(count==6);clean(root);
  }
 }
 // Known offer totals are verified before atomic commit, independently of root closure.
 {lt_directory::Sink sink((root/"wrong-total").string(),"目录 资料 👋");assert(feed(sink,tree));assert(!sink.finish(18)&&sink.error()==19);assert(!fs::exists(root/"wrong-total"));}clean(root);
 {lt_directory::Sink sink((root/"known-total").string(),"目录 资料 👋");assert(feed(sink,tree)&&sink.finish(17));}clean(root);
 // Existing directories, files and symlink targets are never replaced.
 auto existing=root/"existing";fs::create_directory(existing);std::ofstream(existing/"keep")<<"sentinel";
 for(auto target:{existing,existing/"keep"}){bool rejected=false;try{lt_directory::Sink sink(target.string(),"目录 资料 👋");}catch(...){rejected=true;}assert(rejected&&read(existing/"keep")=="sentinel");}clean(root);
 fs::create_directory_symlink(existing,root/"alias");bool rejected=false;try{lt_directory::Sink sink((root/"alias"/"new").string(),"目录 资料 👋");}catch(...){rejected=true;}assert(rejected&&!fs::exists(existing/"new"));
 rejected=false;try{lt_directory::Sink sink((root/"alias").string(),"目录 资料 👋");}catch(...){rejected=true;}assert(rejected&&fs::is_symlink(root/"alias"));clean(root);
 // A target created after selection wins atomic RENAME_EXCL; staging cleans up.
 auto race=root/"raced";{lt_directory::Sink sink(race.string(),"目录 资料 👋");assert(feed(sink,tree));fs::create_directory(race);std::ofstream(race/"keep")<<"race";assert(!sink.finish()&&!sink.committed());}assert(read(race/"keep")=="race");clean(root);
 for(size_t cut:{size_t(0),size_t(3),fields.at("root.header").size()+fields.at("nested.header").size()+fields.at("regular17.header").size()+3,tree.size()-1}){
  auto target=root/"truncated";{lt_directory::Sink sink(target.string(),"目录 资料 👋");assert(feed(sink,Bytes(tree.begin(),tree.begin()+cut)));assert(!sink.finish()&&!sink.feed(tree.data(),1));}assert(!fs::exists(target));clean(root);
 }
 {lt_directory::Sink sink((root/"cancelled").string(),"目录 资料 👋");assert(feed(sink,tree));sink.cancel();assert(!sink.finish());}assert(!fs::exists(root/"cancelled"));clean(root);
 {lt_directory::Sink sink((root/"abandoned").string(),"目录 资料 👋");assert(feed(sink,Bytes(tree.begin(),tree.begin()+tree.size()/2)));}assert(!fs::exists(root/"abandoned"));clean(root);
 auto invalid=tree;invalid.push_back('x');{lt_directory::Sink sink((root/"bad-tail").string(),"目录 资料 👋");assert(!feed(sink,invalid)&&!sink.finish());}assert(!fs::exists(root/"bad-tail"));clean(root);
 // Inject a link only in this owned test staging tree: no-follow/exclusive
 // creation refuses it; cleanup unlinks the link and preserves the referent.
 {lt_directory::Sink sink((root/"collision").string(),"目录 资料 👋");fs::path stage;for(auto &entry:fs::directory_iterator(root))if(entry.path().filename().string().find(".LanTrans-dir-")==0)stage=entry.path();assert(!stage.empty());fs::create_directory_symlink(existing,stage/"嵌套");assert(!feed(sink,tree)&&!sink.finish());}
 assert(read(existing/"keep")=="sentinel");clean(root);
 fs::remove_all(root);
 std::cout<<"PASS staged directory sink: exact nested/empty/zero bytes, fragmented feeds, absent final until finish, atomic no-overwrite race, no-follow parent/entry, early EOF/cancel/destructor/tail cleanup; owned temporary fixtures only\n";
}
