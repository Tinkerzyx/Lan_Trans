#pragma once
#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <vector>
#ifdef LANTRANS_IPCORE_TESTING
#include <atomic>
#endif
namespace lt_directory {
struct ProducerImpl;
#ifdef LANTRANS_IPCORE_TESTING
// Test-library-only observation/barrier: never compiled into the product.
struct ProducerTestHooks {
 std::atomic<unsigned> names{0},attributes{0};
 std::atomic<bool> pauseEnumeration{false};
};
#endif
uint64_t measureDirectory(int root,const std::function<bool()> &stopped = {});
std::string wireRootName(const std::string &path);
class Producer {
 std::unique_ptr<ProducerImpl> impl_;
 void start();
public:
 // Path drives original traversal; borrowed root fd pins the selected directory.
 Producer(const std::string &path,int root);
#ifdef LANTRANS_IPCORE_TESTING
 Producer(const std::string &path,int root,ProducerTestHooks *testHooks);
#endif
 ~Producer();
 Producer(const Producer&)=delete;Producer& operator=(const Producer&)=delete;
 // 0=chunk, 4=not yet available, 8=end, other=failure. Never blocks consumer.
 int next(std::vector<uint8_t> &);
};
}
