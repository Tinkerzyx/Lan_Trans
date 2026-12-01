#pragma once
#include <cstdint>
#include <memory>
#include <string>
#include <vector>
namespace lt_directory {
struct ProducerImpl;
std::string wireRootName(const std::string &path);
class Producer {
 std::unique_ptr<ProducerImpl> impl_;
public:
 // Path drives original traversal; borrowed root fd pins the selected directory.
 Producer(const std::string &path,int root);
 ~Producer();
 Producer(const Producer&)=delete;Producer& operator=(const Producer&)=delete;
 // 0=chunk, 4=not yet available, 8=end, other=failure. Never blocks consumer.
 int next(std::vector<uint8_t> &);
};
}
