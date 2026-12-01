#ifndef LANTRANS_CHAT_STORE_H
#define LANTRANS_CHAT_STORE_H
#include "MacCrypto.h"
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>
namespace lt_chat {
struct StoreError:std::runtime_error {
 const char *code;
 explicit StoreError(const char *why):std::runtime_error(why),code(why){}
};
using Key=std::unique_ptr<LT_CKey,decltype(&LT_MacCryptoKeyFree)>;
std::vector<uint8_t> exportPublic(const LT_CKey *);
std::string fingerprint(const std::vector<uint8_t> &);
// Existing v1 key-exchange codec shared by the old session and original-core adapter.
Key parsePublicAnswer(const uint8_t *,uint32_t);
Key parsePublicAnswer(const uint8_t *,uint32_t,uint32_t *capabilities);
std::string publicAnswer(const LT_CKey *,uint32_t capabilities);
bool publicRequestSupported(const uint8_t *,uint32_t);
// Descriptor-relative, no-follow store; path supplied internally by production
// entry or an isolated test harness, never by a production CLI/environment.
class Store {
 int directory=-1,trustDirectory=-1;
 public:
 explicit Store(const std::string &path);
 ~Store();Store(const Store &)=delete;Store &operator=(const Store &)=delete;
 Key ownKey{nullptr,LT_MacCryptoKeyFree};
 // 0 unknown, 1 pinned match. Throws on unsafe data/key changes.
 int check(const std::string &token,const std::vector<uint8_t> &publicDer);
 void accept(const std::string &token,const std::vector<uint8_t> &publicDer);
};
std::string productionStorePath();
}
#endif
