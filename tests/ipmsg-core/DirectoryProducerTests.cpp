#include "CoreDirectoryProducer.h"
#include "CoreDirectorySink.h"
#include <filesystem>
#include <fstream>
#include <chrono>
#include <cassert>
#include <iostream>
namespace fs=std::filesystem;
static int drain(lt_directory::Producer &p,lt_directory::Sink *sink=nullptr,std::ostream *capture=nullptr){auto end=std::chrono::steady_clock::now()+std::chrono::seconds(90);for(;;){std::vector<uint8_t> bytes;int status=p.next(bytes);if(!status){assert(!bytes.empty()&&bytes.size()<=32768);if(capture){for(auto byte:bytes)*capture<<"0123456789abcdef"[byte>>4]<<"0123456789abcdef"[byte&15];}if(sink)assert(sink->feed(bytes.data(),uint32_t(bytes.size())));}else if(status==4){assert(std::chrono::steady_clock::now()<end);usleep(1000);}else return status;}}
static void noStaging(const fs::path &base){for(const auto &item:fs::directory_iterator(base))assert(item.path().filename().string().find(".LanTrans-dir-")!=0);}
static void enumerationTests(const fs::path &base){
 auto wide=base/"wide";fs::create_directory(wide);
 for(unsigned i=0;i<54000;i++)std::ofstream(wide/("file-"+std::to_string(i)))<<"data";
 int fd=lt_file_paths::openDirectory(wide.string());assert(fd>=0);
 // Actual original producer -> actual disk sink exceeds observed real-case count.
 assert(lt_directory::measureDirectory(fd)==216000);
 // Deterministically queue at least128 formatter file headers before draining.
 // The old one-write-per-next implementation returns only a root header here.
 {lt_directory::ProducerTestHooks hooks;lt_directory::Producer p(wide.string(),fd,&hooks);
  auto deadline=std::chrono::steady_clock::now()+std::chrono::seconds(30);
  while(hooks.attributes<128){assert(std::chrono::steady_clock::now()<deadline);usleep(1000);}
  std::vector<uint8_t> block;assert(p.next(block)==0&&block.size()>1024&&block.size()<=32768);
 }

 {lt_directory::ProducerTestHooks hooks;lt_directory::Producer p(wide.string(),fd,&hooks);lt_directory::Sink sink((base/"wide-saved").string(),"wide");assert(drain(p,&sink)==8&&sink.finish());assert(sink.completed()==216000&&hooks.names==54000&&hooks.attributes==54000);}
 for(unsigned i=0;i<54000;i++){std::ifstream f(base/"wide-saved"/("file-"+std::to_string(i)));std::string value;f>>value;assert(value=="data");}noStaging(base);
 // Deterministic barrier inside readdir processing, not a timed large-file
 // guess: cancellation must release the worker and join without enumeration.
 {lt_directory::ProducerTestHooks hooks;hooks.pauseEnumeration=true;
  auto p=std::make_unique<lt_directory::Producer>(wide.string(),fd,&hooks);
  lt_directory::Sink sink((base/"wide-cancelled").string(),"wide");
  auto deadline=std::chrono::steady_clock::now()+std::chrono::seconds(3);
  while(hooks.names==0){assert(std::chrono::steady_clock::now()<deadline);usleep(1000);}
  auto start=std::chrono::steady_clock::now();p.reset();
  assert(std::chrono::steady_clock::now()-start<std::chrono::seconds(3));
  assert(hooks.names==1&&hooks.attributes==0);sink.cancel();
 }
 assert(!fs::exists(base/"wide-cancelled"));noStaging(base);
 close(fd);
 // Reservation is global across pending parent lists and nested siblings.
 auto nested=base/"budget-tree";fs::create_directories(nested/"a");fs::create_directories(nested/"b");
 for(const auto *name:{"a","b"})for(unsigned i=0;i<2050;i++)std::ofstream(nested/name/("file-"+std::to_string(i)));
 fd=lt_file_paths::openDirectory(nested.string());assert(fd>=0);
 {lt_directory::ProducerTestHooks hooks;{lt_directory::Producer p(nested.string(),fd,&hooks);lt_directory::Sink sink((base/"nested-rejected").string(),"budget-tree");assert(drain(p,&sink)==8&&sink.finish());}assert(hooks.names==4102&&hooks.attributes==4102);}
 close(fd);assert(fs::exists(base/"nested-rejected"));noStaging(base);
}
int main(int argc,char **argv){
 std::ofstream capture;if(argc==2){capture.open(argv[1]);assert(capture);capture<<"# Actual Mac original sendDirectory/formatter via bounded producer; selected temporary fixtures; plaintext tree, not encrypted capture\ntree.stream ";}
 char temp[]="/tmp/lantrans-directory-producer.XXXXXX";assert(mkdtemp(temp));char *real=realpath(temp,nullptr);assert(real);fs::path base=real;free(real);auto root=base/"目录 资料 👋";
 fs::create_directories(root/"嵌套"/"empty");std::ofstream(root/"嵌套"/"中文 文件.bin")<<"directory fixture";std::ofstream(root/"zero.bin");std::ofstream(root/"a:b.bin")<<"colon";
 int fd=lt_file_paths::openDirectory(root.string());assert(fd>=0);
 {lt_directory::Producer p(root.string(),fd);lt_directory::Sink sink((base/"saved").string(),lt_directory::wireRootName(root.string()));assert(drain(p,&sink,argc==2?&capture:nullptr)==8&&sink.finish());if(argc==2){capture<<"\n";capture.flush();assert(capture);}}
 assert(fs::file_size(base/"saved"/"嵌套"/"中文 文件.bin")==17&&fs::is_empty(base/"saved"/"嵌套"/"empty")&&fs::file_size(base/"saved"/"zero.bin")==0&&fs::file_size(base/"saved"/"a_b.bin")==5);
 fs::create_symlink(root/"zero.bin",root/"unsupported-link");{lt_directory::Producer p(root.string(),fd);assert(drain(p)==6);}fs::remove(root/"unsupported-link");
 {std::ofstream out(root/"large.bin",std::ios::binary);std::string block(32768,'x');for(unsigned i=0;i<512;i++)out.write(block.data(),block.size());}
 {auto start=std::chrono::steady_clock::now();{lt_directory::Producer p(root.string(),fd);usleep(100000);}assert(std::chrono::steady_clock::now()-start<std::chrono::seconds(3));}
 {lt_directory::Producer p(root.string(),fd);usleep(100000);std::ofstream(root/"large.bin",std::ios::app)<<"changed";assert(drain(p)==6);}
 close(fd);enumerationTests(base);fs::remove_all(base);
 std::cout<<"PASS actual original sendDirectory/header producer -> staged sink, UTF8/nested/zero/empty/colon, bounded global enumeration/boundary/early reject, deterministic enumeration cancellation/join/cleanup, bounded backpressure cancellation/join, unsupported link and changed source rejected; local fixtures, no network\n";
}
