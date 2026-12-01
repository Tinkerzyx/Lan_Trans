#include "CoreDirectoryProducer.h"
#include "CoreDirectorySink.h"
#include <filesystem>
#include <fstream>
#include <chrono>
#include <cassert>
#include <iostream>
namespace fs=std::filesystem;
static int drain(lt_directory::Producer &p,lt_directory::Sink *sink=nullptr,std::ostream *capture=nullptr){auto end=std::chrono::steady_clock::now()+std::chrono::seconds(10);for(;;){std::vector<uint8_t> bytes;int status=p.next(bytes);if(!status){assert(!bytes.empty());if(capture){for(auto byte:bytes)*capture<<"0123456789abcdef"[byte>>4]<<"0123456789abcdef"[byte&15];}if(sink)assert(sink->feed(bytes.data(),uint32_t(bytes.size())));}else if(status==4){assert(std::chrono::steady_clock::now()<end);usleep(1000);}else return status;}}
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
 close(fd);fs::remove_all(base);
 std::cout<<"PASS actual original sendDirectory/header producer -> staged sink, UTF8/nested/zero/empty/colon, bounded backpressure cancellation/join, unsupported link and changed source rejected; local fixtures, no network\n";
}
